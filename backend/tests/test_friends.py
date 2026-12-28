from datetime import timedelta
from uuid import uuid4

import pytest
from sqlalchemy import delete, update

from app.db.models import ActivityDaily, Friendship, User
from app.db.postgres import get_session_factory
from app.services.local_date import local_today
from tests.auth_helpers import auth_headers, register_verified


@pytest.mark.asyncio
async def test_friend_invites_and_private_challenge_are_revocable(client):
    users = []

    async def register():
        response = await register_verified(client, json={
            'email': f'friend-{uuid4().hex}@example.com', 'password': 'password123',
        })
        assert response.status_code == 200, response.text
        headers = auth_headers(response.json()['access_token'])
        user_id = (await client.get('/auth/me', headers=headers)).json()['id']
        users.append(user_id)
        return user_id, headers

    async def invite(headers):
        response = await client.post('/friends/invites', headers=headers)
        assert response.status_code == 200, response.text
        return response.json()['code']

    async def friends(headers):
        response = await client.get('/friends', headers=headers)
        assert response.status_code == 200, response.text
        return response.json()['friends']

    try:
        inviter_id, inviter = await register()
        receiver_id, receiver = await register()
        stranger_id, stranger = await register()
        assert await friends(receiver) == []
        replaced = await invite(inviter)
        code = await invite(inviter)
        assert (await client.post('/friends/accept', json={'code': replaced}, headers=receiver)).status_code == 404
        assert (await client.post('/friends/accept', json={'code': code}, headers=inviter)).status_code == 400
        assert (await client.post('/friends/accept', json={'code': code}, headers=receiver)).status_code == 204
        assert (await client.post('/friends/accept', json={'code': code}, headers=stranger)).status_code == 404
        assert (await friends(inviter))[0]['id'] == receiver_id
        assert (await friends(receiver))[0]['id'] == inviter_id
        assert await friends(stranger) == []
        assert (await client.post(f'/friends/{inviter_id}/challenge', headers=stranger)).status_code == 409

        day = local_today()
        first, second = sorted((inviter_id, receiver_id))
        async with get_session_factory()() as session:
            await session.execute(update(Friendship).where(
                Friendship.first_id == first, Friendship.second_id == second,
            ).values(challenge_start=day - timedelta(days=1)))
            session.add_all([
                ActivityDaily(user_id=inviter_id, local_date=day.isoformat(), eligible_steps=1000, source='test', sync_key=uuid4().hex),
                ActivityDaily(user_id=receiver_id, local_date=day.isoformat(), eligible_steps=999, source='test', sync_key=uuid4().hex),
                ActivityDaily(user_id=receiver_id, local_date=(day - timedelta(days=2)).isoformat(), eligible_steps=1500, source='test', sync_key=uuid4().hex),
                ActivityDaily(user_id=stranger_id, local_date=day.isoformat(), eligible_steps=3000, source='test', sync_key=uuid4().hex),
            ])
            await session.commit()

        my_row = (await friends(receiver))[0]
        assert my_row['my_days'] == 0
        assert my_row['friend_days'] == 1
        assert 'email' not in my_row and 'total_steps' not in my_row
        assert (await client.delete(f'/friends/{inviter_id}', headers=receiver)).status_code == 204
        assert await friends(inviter) == []
        assert await friends(receiver) == []

        revoked = await invite(inviter)
        assert (await client.delete('/friends/invites/current', headers=inviter)).status_code == 204
        assert (await client.post('/friends/accept', json={'code': revoked}, headers=receiver)).status_code == 404
    finally:
        if users:
            async with get_session_factory()() as session:
                await session.execute(delete(User).where(User.id.in_(users)))
                await session.commit()


@pytest.mark.asyncio
async def test_direct_requests_are_private_idempotent_and_accept_in_app(client):
    users = []

    async def create_walker():
        email = f'walker-{uuid4().hex}@example.com'
        response = await register_verified(client, json={'email': email, 'password': 'password123'})
        assert response.status_code == 200, response.text
        headers = auth_headers(response.json()['access_token'])
        users.append((await client.get('/auth/me', headers=headers)).json()['id'])
        return email, headers

    try:
        _, sender = await create_walker()
        recipient_email, recipient = await create_walker()
        stranger_email, stranger = await create_walker()
        assert (await client.patch('/users/me', headers=sender, json={'display_name': 'Amina'})).status_code == 200
        for address in ('missing@example.com', recipient_email.upper(), recipient_email):
            assert (await client.post('/friends/requests', headers=sender, json={'email': address})).status_code == 204

        inbox = await client.get('/friends/requests', headers=recipient)
        assert inbox.status_code == 200, inbox.text
        assert len(inbox.json()) == 1
        item = inbox.json()[0]
        assert item['sender_name'] == 'Amina'
        assert set(item) == {'id', 'sender_name'}
        assert (await client.get('/friends/requests', headers=stranger)).json() == []
        accept = f"/friends/requests/{item['id']}/accept"
        assert (await client.post(accept, headers=stranger)).status_code == 404
        assert (await client.post(accept, headers=recipient)).status_code == 204
        assert (await client.get('/friends/requests', headers=recipient)).json() == []
        assert len((await client.get('/friends', headers=sender)).json()['friends']) == 1
        recipient_friends = (await client.get('/friends', headers=recipient)).json()['friends']
        assert len(recipient_friends) == 1
        assert recipient_friends[0]['display_name'] == 'Amina'

        assert (await client.post('/friends/requests', headers=sender, json={'email': stranger_email})).status_code == 204
        item = (await client.get('/friends/requests', headers=stranger)).json()[0]
        assert (await client.delete(f"/friends/requests/{item['id']}", headers=stranger)).status_code == 204
        assert (await client.post('/friends/requests', headers=sender, json={'email': stranger_email})).status_code == 204
        assert (await client.get('/friends/requests', headers=stranger)).json() == []
    finally:
        if users:
            async with get_session_factory()() as session:
                await session.execute(delete(User).where(User.id.in_(users)))
                await session.commit()
