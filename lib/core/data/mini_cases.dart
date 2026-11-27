import '../models/models.dart';

/// Sixty-second fiction for the daily mini case. Everyone sees the same one
/// each day: [miniForDay] and the SQL function `jury_today_mini` both pick by
/// days since [miniEpoch], in id order. Regenerate the SQL seed with
/// `dart run tool/export_case_seed.dart` after editing.
final miniEpoch = DateTime.utc(2026, 1, 1);

MiniCase miniForDay(DateTime indiaDay) {
  final day = DateTime.utc(indiaDay.year, indiaDay.month, indiaDay.day);
  final index = day.difference(miniEpoch).inDays % miniCases.length;
  return miniCases[index < 0 ? index + miniCases.length : index];
}

const miniCases = [
  MiniCase(
    id: 'm01',
    title: 'The Borrowed Ladder',
    category: 'Civil',
    scenario:
        'Priya lent her neighbour Tom an aluminium ladder. It came back with a bent rung. Tom says the rung was already loose when he took it.',
    clues: [
      'Priya’s photo from last spring shows the ladder in use, every rung straight.',
      'Tom used it on uneven paving, which the ladder’s label warns against.',
    ],
    question: 'Is Tom more likely than not responsible for the bent rung?',
  ),
  MiniCase(
    id: 'm02',
    title: 'Two Keys, One Bike',
    category: 'Criminal',
    scenario:
        'A café’s delivery bike vanished overnight. Only two staff, Ravi and Lena, hold keys to the lock. Ravi opened the café the next morning.',
    clues: [
      'The lock was found open, not cut.',
      'Lena’s key was in the shared drawer all night, the manager says.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Ravi took the bike?',
  ),
  MiniCase(
    id: 'm03',
    title: 'The Late Cake',
    category: 'Civil',
    scenario:
        'A bakery promised a birthday cake by 4 pm. It arrived at 5:30 and the party had moved on. The customer wants a full refund.',
    clues: [
      'The order slip says “4 pm, weather permitting”.',
      'It was sunny all day; the delay came from a missed booking.',
    ],
    question: 'Is the customer more likely than not owed a full refund?',
  ),
  MiniCase(
    id: 'm04',
    title: 'Paint on the Wall',
    category: 'Criminal',
    scenario:
        'Fresh paint appeared on a school’s side wall after a football match. A student, Sam, was seen near the wall with paint on his sleeve.',
    clues: [
      'Sam was helping repaint the pavilion that afternoon.',
      'The wall paint is blue; the pavilion paint is white.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Sam painted the wall?',
  ),
  MiniCase(
    id: 'm05',
    title: 'The Unreturned Deposit',
    category: 'Civil',
    scenario:
        'Mira moved out of a flat and her landlord kept her deposit for a stained carpet. Mira says the stain was there when she moved in.',
    clues: [
      'The move-in checklist, signed by both, lists the carpet as “good”.',
      'Mira’s move-in photos are blurry and the stain cannot be seen either way.',
    ],
    question:
        'Is the landlord more likely than not entitled to keep the deposit?',
  ),
  MiniCase(
    id: 'm06',
    title: 'The Missing Trophy',
    category: 'Criminal',
    scenario:
        'A chess club’s trophy disappeared from an unlocked cabinet. Club member Ana had argued that she deserved to keep it for a year.',
    clues: [
      'Ana left the club early that evening, before the trophy was missed.',
      'The cabinet was unlocked and the hall was open to the public.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Ana took the trophy?',
  ),
  MiniCase(
    id: 'm07',
    title: 'The Shared Fence',
    category: 'Civil',
    scenario:
        'Two neighbours agreed to split the cost of a new fence. One paid the builder in full and now asks the other for half.',
    clues: [
      'Their agreement was a text: “Happy to go halves on the fence.”',
      'The final fence cost twice the quote they had both seen.',
    ],
    question:
        'Does the other neighbour more likely than not owe half the full cost?',
  ),
  MiniCase(
    id: 'm08',
    title: 'The Window Seat',
    category: 'Criminal',
    scenario:
        'A train ticket inspector says Dev showed an expired pass. Dev says the inspector misread the date on a cracked phone screen.',
    clues: [
      'The transit app records Dev’s pass renewing two minutes after the check.',
      'Dev says the renewal was automatic and simply late to show.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Dev travelled without a valid pass?',
  ),
  MiniCase(
    id: 'm09',
    title: 'The Cancelled Lessons',
    category: 'Civil',
    scenario:
        'A parent paid upfront for ten piano lessons. The teacher cancelled the last four after moving to another city and offered online lessons instead.',
    clues: [
      'The booking said lessons were “in person, at the studio”.',
      'The parent attended one online lesson before asking for money back.',
    ],
    question:
        'Is the parent more likely than not owed a refund for the last four lessons?',
  ),
  MiniCase(
    id: 'm10',
    title: 'The Lost Parcel',
    category: 'Civil',
    scenario:
        'A courier’s app marked a parcel “delivered to porch” but the buyer says it never arrived. The seller refuses a refund.',
    clues: [
      'The delivery photo shows a porch with a red door; the buyer’s door is green.',
      'The buyer’s street has two houses with the same number on different blocks.',
    ],
    question: 'Is the buyer more likely than not owed a refund by the seller?',
  ),
  MiniCase(
    id: 'm11',
    title: 'The Scratched Car',
    category: 'Criminal',
    scenario:
        'A long scratch appeared on a parked car after an argument over a parking space. The other driver, Kim, was seen walking past the car.',
    clues: [
      'Kim was carrying shopping bags in both hands, says a witness.',
      'A metal key ring was found near the car. Nobody has claimed it.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Kim scratched the car?',
  ),
  MiniCase(
    id: 'm12',
    title: 'The Group Gift',
    category: 'Civil',
    scenario:
        'Six colleagues agreed to share a farewell gift. Arjun bought it, and one colleague now refuses to pay her share, saying the gift was too expensive.',
    clues: [
      'The group chat set a budget of “around 3,000”.',
      'The gift cost 4,800, and Arjun did not tell anyone before buying.',
    ],
    question: 'Does the colleague more likely than not owe her full share?',
  ),
  MiniCase(
    id: 'm13',
    title: 'The Open Gate',
    category: 'Civil',
    scenario:
        'A farmer’s goats wandered into a neighbour’s garden and ate the vegetables. The farmer says a walker left the gate open.',
    clues: [
      'The gate has a sign asking walkers to close it, and a latch that sticks.',
      'The farmer had promised months ago to fix the latch.',
    ],
    question:
        'Is the farmer more likely than not responsible for the garden damage?',
  ),
  MiniCase(
    id: 'm14',
    title: 'The Exam Paper',
    category: 'Criminal',
    scenario:
        'A copy of next week’s exam was found in a student WhatsApp group. Teaching assistant Noor had printed the papers the day before.',
    clues: [
      'The leaked copy is a photo of a printed page with a coffee ring.',
      'Three staff used the same printer room that afternoon.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Noor leaked the exam?',
  ),
  MiniCase(
    id: 'm15',
    title: 'The Noisy Studio',
    category: 'Civil',
    scenario:
        'A music teacher rents a ground-floor studio. The tenant upstairs says the noise broke the building’s rules and wants the lessons stopped.',
    clues: [
      'Building rules ban “amplified music after 8 pm”.',
      'The lessons are acoustic and end at 7:30, but drums were heard at 8:15 once.',
    ],
    question: 'Did the teacher more likely than not break the building rules?',
  ),
  MiniCase(
    id: 'm16',
    title: 'The Raffle Money',
    category: 'Criminal',
    scenario:
        'A charity raffle tin came up 2,000 short after the fair. Volunteer Joel counted the money alone at the end of the day.',
    clues: [
      'The tin was left on a public table for an hour before the count.',
      'Joel’s count sheet is neat and signed, and matches the bank deposit.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Joel took the money?',
  ),
  MiniCase(
    id: 'm17',
    title: 'The Faded Mural',
    category: 'Civil',
    scenario:
        'A café paid an artist for a mural guaranteed for five years. After two years, it has faded badly on the sunny side.',
    clues: [
      'The artist’s contract says the guarantee covers “normal indoor conditions”.',
      'The mural is indoors, but behind a large south-facing window.',
    ],
    question:
        'Is the artist more likely than not obliged to repaint the mural?',
  ),
  MiniCase(
    id: 'm18',
    title: 'The Borrowed Laptop',
    category: 'Criminal',
    scenario:
        'An office laptop went missing after a team event. Intern Leo had borrowed it for a presentation and says he returned it to the desk.',
    clues: [
      'The desk camera was off for maintenance that evening.',
      'The laptop last connected to the office Wi-Fi an hour after Leo left.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Leo kept the laptop?',
  ),
  MiniCase(
    id: 'm19',
    title: 'The Wedding Photos',
    category: 'Civil',
    scenario:
        'A couple paid a photographer for 300 edited photos. They received 180 and the photographer says the rest were too blurry to deliver.',
    clues: [
      'The contract promises “up to 300 edited images”.',
      'The couple saw the photographer’s camera fail twice during the evening.',
    ],
    question:
        'Is the couple more likely than not owed money back for the missing photos?',
  ),
  MiniCase(
    id: 'm20',
    title: 'The Broken Vase',
    category: 'Criminal',
    scenario:
        'A rare vase was found broken in a gallery after closing. Cleaner Omar says it was already on the floor when he arrived.',
    clues: [
      'The plinth wobbles; staff had reported it twice.',
      'Omar’s shift log shows he entered the room at 9:05; the alarm logged a vibration at 9:02.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Omar broke the vase?',
  ),
  MiniCase(
    id: 'm21',
    title: 'The Delayed Flight Refund',
    category: 'Civil',
    scenario:
        'A travel agent rebooked a client onto a later flight after a cancellation. The client missed a concert and wants the ticket price back from the agent.',
    clues: [
      'The agent offered two options; the client chose the cheaper, later one.',
      'The agent knew about the concert from the booking notes.',
    ],
    question:
        'Is the agent more likely than not responsible for the client’s concert ticket?',
  ),
];
