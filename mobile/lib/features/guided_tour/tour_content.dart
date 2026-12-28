class TourStop {
  final int tab;
  final String? target;
  final String title, message, clip;

  const TourStop(
    this.tab,
    this.target,
    this.title,
    this.message, {
    this.clip = 'point',
  });
}

/// One action per stop. The tour never claims a reward or changes tracking.
const tourStops = [
  TourStop(
    0,
    null,
    'Quick tour',
    'See how to walk, earn points and use a voucher.',
    clip: 'wave',
  ),
  TourStop(
    0,
    'steps.total',
    'Track your steps',
    'Carry your phone on walks. Tap your goal to change your daily target.',
  ),
  TourStop(
    0,
    'steps.friends',
    'Walk with friends',
    'Open Friends to send an invite or accept a request.',
  ),
  TourStop(
    1,
    'points.balance',
    'Check your points',
    'Eligible steps earn points after they sync.',
  ),
  TourStop(
    2,
    'rewards.filters',
    'Find a voucher',
    'Search offers or select Within my points to see what you can afford.',
    clip: 'gift',
  ),
  TourStop(
    3,
    'wallet.voucher',
    'Use a voucher',
    'At the store, open Show voucher and let the cashier scan it.',
    clip: 'letter',
  ),
  TourStop(
    4,
    'you.goal',
    'Make it yours',
    'Open You to edit your profile or change your daily goal.',
    clip: 'celebrate',
  ),
];
