"""Private friend links with consent on both sides of an expiring invitation."""

from __future__ import annotations

from datetime import date, datetime, timedelta, timezone
from uuid import uuid4

from fastapi import APIRouter, Depends, HTTPException, Path, Response
from pydantic import BaseModel, Field
from sqlalchemy import case, delete, func, or_, select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.models import ActivityDaily, FriendInvite, FriendRequest, Friendship, User, UserStatus
from app.db.postgres import get_session
from app.deps import get_current_user
from app.schemas.auth import EmailIn
from app.services.local_date import local_today

router = APIRouter(prefix='/friends', tags=['friends'])
_WINDOW = timedelta(days=7)
_NEXT_DAY = timedelta(days=1)
_QUALIFYING_STEPS = 1000
_TARGET_DAYS = 5
_MAX_PENDING_PER_SENDER = 20


class InviteOut(BaseModel):
    code: str
    expires_at: datetime


class AcceptInviteIn(BaseModel):
    code: str = Field(pattern=r'^[a-f0-9]{32}$')


class FriendRequestOut(BaseModel):
    id: str
    sender_name: str


class FriendOut(BaseModel):
    id: str
    display_name: str
    challenge_start: date
    challenge_end: date
    my_days: int
    friend_days: int


class FriendsOut(BaseModel):
    today: date
    target_days: int = _TARGET_DAYS
    qualifying_steps: int = _QUALIFYING_STEPS
    friends: list[FriendOut]


async def _walker(current_user: User = Depends(get_current_user)) -> User:
    if current_user.role != 'USER':
        raise HTTPException(403, 'Friend challenges are available to walkers.')
    return current_user


async def _lock_walkers(session: AsyncSession, *ids: str) -> None:
    active = (await session.scalars(
        select(User.id)
        .where(User.id.in_(ids), User.status == UserStatus.ACTIVE, User.role == 'USER')
        .order_by(User.id)
        .with_for_update()
    )).all()
    if len(active) != len(ids):
        raise HTTPException(404, 'This friendship or invitation is no longer available.')


def _request_pair(a: str, b: str):
    return or_(
        (FriendRequest.sender_id == a) & (FriendRequest.recipient_id == b),
        (FriendRequest.sender_id == b) & (FriendRequest.recipient_id == a),
    )


async def _connect(session: AsyncSession, a: str, b: str) -> None:
    first, second = sorted((a, b))
    await session.execute(
        insert(Friendship).values(first_id=first, second_id=second, challenge_start=local_today() + _NEXT_DAY)
        .on_conflict_do_nothing(index_elements=[Friendship.first_id, Friendship.second_id])
    )
    await session.execute(delete(FriendRequest).where(_request_pair(a, b)))


@router.get('/requests', response_model=list[FriendRequestOut])
async def list_friend_requests(
    current_user: User = Depends(_walker),
    session: AsyncSession = Depends(get_session),
) -> list[FriendRequestOut]:
    now = datetime.now(timezone.utc)
    rows = (await session.execute(
        select(FriendRequest.id, FriendRequest.sender_id, User.display_name)
        .join(User, User.id == FriendRequest.sender_id)
        .where(FriendRequest.recipient_id == current_user.id, FriendRequest.expires_at > now,
               FriendRequest.declined_at.is_(None), User.status == UserStatus.ACTIVE)
        .order_by(FriendRequest.created_at.desc())
    )).all()
    return [FriendRequestOut(id=row.id, sender_name=row.display_name or
             'Walker ' + row.sender_id.replace('-', '')[:8]) for row in rows]


@router.post('/requests', status_code=204)
async def send_friend_request(
    payload: EmailIn,
    current_user: User = Depends(_walker),
    session: AsyncSession = Depends(get_session),
) -> Response:
    omitted = Response(status_code=204)
    recipient = await session.scalar(select(User.id).where(
        User.email == payload.email,
        User.status == UserStatus.ACTIVE,
        User.role == 'USER',
    ))
    # Keep the same outward response for an unavailable account or duplicate.
    if recipient is None or recipient == current_user.id:
        return omitted
    try:
        await _lock_walkers(session, current_user.id, recipient)
    except HTTPException:
        return omitted
    now = datetime.now(timezone.utc)
    first, second = sorted((current_user.id, recipient))
    if await session.get(Friendship, (first, second)) is not None:
        return omitted
    outstanding = await session.scalar(select(func.count()).select_from(FriendRequest).where(
        FriendRequest.sender_id == current_user.id, FriendRequest.expires_at > now,
    ))
    if outstanding >= _MAX_PENDING_PER_SENDER:
        return omitted
    if await session.scalar(select(FriendRequest.id).where(
        _request_pair(current_user.id, recipient), FriendRequest.expires_at > now,
    ).limit(1)):
        return omitted
    await session.execute(delete(FriendRequest).where(
        FriendRequest.sender_id == current_user.id, FriendRequest.expires_at <= now,
    ))
    await session.execute(insert(FriendRequest).values(
        id=str(uuid4()), sender_id=current_user.id, recipient_id=recipient,
        created_at=now, expires_at=now + _WINDOW,
    ))
    await session.commit()
    return omitted


@router.post('/requests/{request_id}/accept', status_code=204)
async def accept_friend_request(
    request_id: str = Path(min_length=36, max_length=36),
    current_user: User = Depends(_walker),
    session: AsyncSession = Depends(get_session),
) -> Response:
    ownership = (FriendRequest.id == request_id) & (FriendRequest.recipient_id == current_user.id)
    sender = await session.scalar(select(FriendRequest.sender_id).where(ownership))
    if sender is None:
        raise HTTPException(404, 'This friend request is no longer available.')
    await _lock_walkers(session, sender, current_user.id)
    available = await session.scalar(select(FriendRequest.id).where(
        ownership, FriendRequest.declined_at.is_(None),
        FriendRequest.expires_at > datetime.now(timezone.utc),
    ).with_for_update())
    if available is None:
        raise HTTPException(404, 'This friend request is no longer available.')
    await _connect(session, sender, current_user.id)
    await session.commit()
    return Response(status_code=204)


@router.delete('/requests/{request_id}', status_code=204)
async def decline_friend_request(
    request_id: str = Path(min_length=36, max_length=36),
    current_user: User = Depends(_walker),
    session: AsyncSession = Depends(get_session),
) -> Response:
    now = datetime.now(timezone.utc)
    await session.execute(update(FriendRequest).where(
        FriendRequest.id == request_id, FriendRequest.recipient_id == current_user.id,
        FriendRequest.declined_at.is_(None), FriendRequest.expires_at > now,
    ).values(declined_at=now))
    await session.commit()
    return Response(status_code=204)


@router.get('', response_model=FriendsOut)
async def list_friends(
    current_user: User = Depends(_walker),
    session: AsyncSession = Depends(get_session),
) -> FriendsOut:
    today = local_today()
    peer = case((Friendship.first_id == current_user.id, Friendship.second_id), else_=Friendship.first_id)
    connections = (
        select(peer.label('friend_id'), User.display_name.label('friend_name'), Friendship.challenge_start.label('starts'))
        .join(User, User.id == peer)
        .where(
            or_(Friendship.first_id == current_user.id, Friendship.second_id == current_user.id),
            User.status == UserStatus.ACTIVE,
        )
        .subquery()
    )
    days = ActivityDaily.local_date
    # Compare day keys in the same range used by the activity service. Only
    # qualifying-day counts are returned to an accepted friend.
    rows = (await session.execute(
        select(
            connections.c.friend_id,
            connections.c.friend_name,
            connections.c.starts,
            func.count().filter(ActivityDaily.user_id == current_user.id).label('my_days'),
            func.count().filter(ActivityDaily.user_id == connections.c.friend_id).label('friend_days'),
        )
        .select_from(connections)
        .outerjoin(ActivityDaily, (
            or_(ActivityDaily.user_id == current_user.id, ActivityDaily.user_id == connections.c.friend_id)
            & (ActivityDaily.eligible_steps >= _QUALIFYING_STEPS)
            & (days >= func.to_char(connections.c.starts, 'YYYY-MM-DD'))
            & (days < func.to_char(connections.c.starts + _WINDOW.days, 'YYYY-MM-DD'))
            & (days <= today.isoformat())
        ))
        .group_by(connections.c.friend_id, connections.c.friend_name, connections.c.starts)
        .order_by(connections.c.starts.desc(), connections.c.friend_id)
    )).all()
    return FriendsOut(today=today, friends=[FriendOut(
        id=row.friend_id,
        display_name=row.friend_name or 'Walker ' + row.friend_id.replace('-', '')[:8],
        challenge_start=row.starts,
        challenge_end=row.starts + _WINDOW - _NEXT_DAY,
        my_days=row.my_days,
        friend_days=row.friend_days,
    ) for row in rows])


@router.post('/invites', response_model=InviteOut)
async def create_invite(
    current_user: User = Depends(_walker),
    session: AsyncSession = Depends(get_session),
) -> InviteOut:
    await _lock_walkers(session, current_user.id)
    invite = InviteOut(code=uuid4().hex, expires_at=datetime.now(timezone.utc) + timedelta(hours=24))
    await session.execute(
        insert(FriendInvite).values(user_id=current_user.id, **invite.model_dump())
        .on_conflict_do_update(index_elements=[FriendInvite.user_id], set_=invite.model_dump())
    )
    await session.commit()
    return invite


@router.delete('/invites/current', status_code=204)
async def revoke_invite(
    current_user: User = Depends(_walker),
    session: AsyncSession = Depends(get_session),
) -> Response:
    await session.execute(delete(FriendInvite).where(FriendInvite.user_id == current_user.id))
    await session.commit()
    return Response(status_code=204)


@router.post('/accept', status_code=204)
async def accept_invite(
    payload: AcceptInviteIn,
    current_user: User = Depends(_walker),
    session: AsyncSession = Depends(get_session),
) -> Response:
    inviter_id = await session.scalar(select(FriendInvite.user_id).where(FriendInvite.code == payload.code))
    if inviter_id is None:
        raise HTTPException(404, 'This invite is unavailable or has expired.')
    if inviter_id == current_user.id:
        raise HTTPException(400, 'Ask a different walker for an invite.')
    await _lock_walkers(session, current_user.id, inviter_id)
    consumed = await session.scalar(
        delete(FriendInvite)
        .where(FriendInvite.code == payload.code, FriendInvite.expires_at > datetime.now(timezone.utc))
        .returning(FriendInvite.user_id)
    )
    if consumed is None:
        raise HTTPException(404, 'This invite is unavailable or has expired.')
    await _connect(session, inviter_id, current_user.id)
    await session.commit()
    return Response(status_code=204)


@router.post('/{friend_id}/challenge', status_code=204)
async def restart_challenge(
    friend_id: str = Path(min_length=36, max_length=36),
    current_user: User = Depends(_walker),
    session: AsyncSession = Depends(get_session),
) -> Response:
    await _lock_walkers(session, current_user.id, friend_id)
    first, second = sorted((friend_id, current_user.id))
    today = local_today()
    changed = await session.scalar(
        update(Friendship)
        .where(Friendship.first_id == first, Friendship.second_id == second,
               Friendship.challenge_start <= today - _WINDOW)
        .values(challenge_start=today + _NEXT_DAY)
        .returning(Friendship.first_id)
    )
    if changed is None:
        raise HTTPException(409, 'A new challenge can start after the current week ends.')
    await session.commit()
    return Response(status_code=204)


@router.delete('/{friend_id}', status_code=204)
async def remove_friend(
    friend_id: str = Path(min_length=36, max_length=36),
    current_user: User = Depends(_walker),
    session: AsyncSession = Depends(get_session),
) -> Response:
    first, second = sorted((friend_id, current_user.id))
    await session.execute(delete(Friendship).where(Friendship.first_id == first, Friendship.second_id == second))
    await session.commit()
    return Response(status_code=204)
