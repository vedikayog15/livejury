import '../models/models.dart';

/// Sixty-second fiction for the daily mini case, in stock order. The server
/// releases one a day in this order (`jury_today_mini`), each played once, and
/// repeats an old one as a fresh copy only when all have been out.
/// [miniForDay] is the offline rotation, used in the demo and when the server
/// cannot be reached. Regenerate the SQL seed with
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
  MiniCase(
    id: 'm22',
    title: 'The Spare Key',
    category: 'Criminal',
    scenario:
        'While Rohan was away for a week, 6,000 in cash vanished from his desk drawer. His neighbour Farah had his spare key so she could water his plants, and there was no sign of a break-in.',
    clues: [
      'The lobby guard logged Farah’s last visit at forty minutes; all her other visits took under ten.',
      'Rohan’s cleaner also has a key, and she came in once that week to empty the bins.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Farah took the cash?',
  ),
  MiniCase(
    id: 'm23',
    title: 'The Leaking Ceiling',
    category: 'Civil',
    scenario:
        'Water seeped through the ceiling of Elena’s bathroom and ruined the plaster. Kabir, who owns the flat above, refuses to pay her 18,000 repair bill and blames the building’s old pipes.',
    clues: [
      'The plumber traced the leak to a cracked joint under Kabir’s bathroom floor, on a pipe that serves only his flat.',
      'The joint was part of the building’s original plumbing, and nobody had ever told Kabir it needed checking.',
    ],
    question:
        'Is Kabir more likely than not responsible for Elena’s repair bill?',
  ),
  MiniCase(
    id: 'm24',
    title: 'The Pump Repair',
    category: 'Criminal',
    scenario:
        'Suresh, treasurer of the Amberwood Housing Society, withdrew 12,000 from its account to pay for a water pump repair. He paid the plumber in cash and filed a handwritten receipt.',
    clues: [
      'The plumber says he charged only 4,000, but he keeps no records of his own.',
      'The receipt for 12,000 is signed, and the plumber agrees the signature looks like his.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Suresh kept money from the society’s fund?',
  ),
  MiniCase(
    id: 'm25',
    title: 'The Monthly Cab',
    category: 'Civil',
    scenario:
        'Anjali booked a cab for four colleagues’ daily commute and paid 16,000 upfront for the month. After one week, Marcus started driving himself to work and refused to pay his 4,000 share.',
    clues: [
      'Marcus had written in the group chat, “Count me in for the whole month.”',
      'Marcus says he quit because the cab turned up over twenty minutes late on four of his five days.',
    ],
    question: 'Does Marcus more likely than not owe his full 4,000 share?',
  ),
  MiniCase(
    id: 'm26',
    title: 'The Swapped Lens',
    category: 'Criminal',
    scenario:
        'After a photography club outing, Hugo returned the lens he had borrowed from Sneha. A week later, a camera technician told Sneha it was a cheap copy, not the model she thought she owned.',
    clues: [
      'The serial number on the returned lens does not match the one printed on Sneha’s box.',
      'Sneha bought the lens second-hand from a stranger and had never checked its serial number.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Hugo swapped the lens?',
  ),
  MiniCase(
    id: 'm27',
    title: 'Gift or Loan',
    category: 'Civil',
    scenario:
        'A month before Sanjana’s wedding, her brother Vikas transferred 50,000 to her. Two years later he asked for it back, and Sanjana says it was a wedding gift.',
    clues: [
      'The transfer’s reference line reads “for your big day”.',
      'Months after the wedding, Sanjana texted Vikas, “I haven’t forgotten what I owe you.”',
    ],
    question: 'Does Sanjana more likely than not owe Vikas the 50,000?',
  ),
  MiniCase(
    id: 'm28',
    title: 'The New Bank Account',
    category: 'Criminal',
    scenario:
        'Kavita, office manager at Brightline Studio, paid a printing firm’s 18,000 invoice into a new bank account. The firm never received the money, and the account has since been closed.',
    clues: [
      'Kavita changed the firm’s bank details herself, without the second sign-off that the studio’s rules require.',
      'She had an email, apparently from the printing firm, asking for the change, which the firm says it never sent.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Kavita diverted the money?',
  ),
  MiniCase(
    id: 'm29',
    title: 'The Shared Textbooks',
    category: 'Civil',
    scenario:
        'College roommates Ritika and Arnav split the 8,000 cost of a set of engineering textbooks. After his final exams, Arnav sold the set for 5,000 and kept all of it.',
    clues: [
      'When they bought the books, Arnav texted, “Half each, and we split whatever we get for them later.”',
      'Ritika left the course after one term and told Arnav, “Keep the books, I won’t need them.”',
    ],
    question: 'Does Arnav more likely than not owe Ritika half of the 5,000?',
  ),
  MiniCase(
    id: 'm30',
    title: 'The Extension Cable',
    category: 'Criminal',
    scenario:
        'The Coral Palm Society’s bill for its common-area electricity doubled over three months. The caretaker then found a cable running from a stairwell socket onto Hemant’s balcony.',
    clues: [
      'Hemant bought an electric scooter three months ago and charges it at home every night.',
      'The cable is speckled with paint from the stairwell’s repainting, done two years before Hemant moved in.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Hemant took electricity from the society’s supply?',
  ),
  MiniCase(
    id: 'm31',
    title: 'The Overflowing Tank',
    category: 'Civil',
    scenario:
        'Gopal switched on his building’s water pump one night and forgot to turn it off. The rooftop tank overflowed for hours, and water ran down the stairwell into the basement, soaking furniture stored by three families.',
    clues: [
      'A notice beside the pump switch reads “Never leave the motor running unattended”.',
      'The tank’s automatic cut-off had been broken for months, and residents had reported it to the society twice.',
    ],
    question:
        'Is Gopal more likely than not responsible for the damaged furniture?',
  ),
  MiniCase(
    id: 'm32',
    title: 'The Long Breaks',
    category: 'Criminal',
    scenario:
        'Viktor won the 25,000 prize at a chess club’s open tournament. His opponent in the final, Meenal, says he got outside help during his trips out of the hall.',
    clues: [
      'Viktor left the hall four times in the final, and each move he played on returning matched a computer’s top choice.',
      'An arbiter searched him after his third trip and found only a pen, a handkerchief and his house keys.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Viktor cheated in the final?',
  ),
  MiniCase(
    id: 'm33',
    title: 'The Band Name',
    category: 'Civil',
    scenario:
        'Ryan named his weekend band Paper Lanterns and played in it for six years. After he left, the other three members kept performing as Paper Lanterns, and Ryan wants them to stop.',
    clues: [
      'Ryan’s notebook from the band’s first week shows the name in his handwriting, beside three crossed-out ideas.',
      'Every gig contract and the band’s shared bank account were set up in all four members’ names.',
    ],
    question:
        'Is Ryan more likely than not entitled to stop the others using the name?',
  ),
  MiniCase(
    id: 'm34',
    title: 'The Taxi Receipt',
    category: 'Criminal',
    scenario:
        'Neel claimed 2,400 for a taxi to a client meeting. The taxi firm named on his receipt says it has no record of the ride, and his employer accuses him of faking the claim.',
    clues: [
      'The client confirms Neel arrived on time for the meeting, forty kilometres from his office.',
      'The receipt’s number is in a format the taxi firm stopped using two years ago.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Neel faked the receipt?',
  ),
  MiniCase(
    id: 'm35',
    title: 'The Broken Geyser',
    category: 'Civil',
    scenario:
        'The geyser in Ines’s rented flat broke down in the middle of winter. She paid 6,500 for a new one and took it off her rent, but her landlord, Prakash, insists on the full rent.',
    clues: [
      'The lease says the tenant pays for “minor repairs and the upkeep of appliances”.',
      'The electrician’s note says the geyser was fourteen years old and had simply worn out.',
    ],
    question:
        'Is Ines more likely than not entitled to take the 6,500 off her rent?',
  ),
  MiniCase(
    id: 'm36',
    title: 'The Blue Bicycle',
    category: 'Criminal',
    scenario:
        'Lata’s blue bicycle vanished from her society’s bike shed and turned up a day later at the railway station. CCTV shows her neighbour Joseph wheeling a blue bicycle out of the shed at 6:10 that morning.',
    clues: [
      'Joseph owns the same model in the same colour, and rides it to the station most mornings.',
      'The guard says Joseph’s own bicycle stood in the shed all that day with a flat tyre.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Joseph took Lata’s bicycle?',
  ),
  MiniCase(
    id: 'm37',
    title: 'The Cracked Plaster',
    category: 'Civil',
    scenario:
        'Anand spent six weeks renovating his flat, including knocking down a kitchen wall. His neighbour Grace then found long cracks in the plaster on their shared wall and wants 22,000 for repairs.',
    clues: [
      'Grace’s photo from the first day of the work shows the shared wall smooth and unmarked.',
      'A surveyor found similar cracks in four other flats in the thirty-year-old building, none of them near any renovation.',
    ],
    question:
        'Is Anand more likely than not responsible for the cracks in Grace’s wall?',
  ),
  MiniCase(
    id: 'm38',
    title: 'The Sublet Letter',
    category: 'Criminal',
    scenario:
        'Ishita sublet her rented flat while she worked abroad for three months. She showed the subtenant a letter of permission signed by her landlord, Rajeev, who says he never signed it.',
    clues: [
      'A handwriting expert says the loops in the signature differ from Rajeev’s signature on the lease.',
      'In May, Rajeev had emailed Ishita, “Subletting is fine by me, send me something to sign.”',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Ishita forged Rajeev’s signature?',
  ),
  MiniCase(
    id: 'm39',
    title: 'The Training Bond',
    category: 'Civil',
    scenario:
        'Tara’s employer paid 60,000 for her to attend a three-month design course. She resigned four months after finishing it, and the company wants the full fee back.',
    clues: [
      'Tara signed a bond promising to repay the fee if she left “within one year of completing training”.',
      'Her manager’s email before the course called it “a perk for the whole team, no strings attached”.',
    ],
    question: 'Does Tara more likely than not owe the company the full 60,000?',
  ),
  MiniCase(
    id: 'm40',
    title: 'The Twin Suitcases',
    category: 'Criminal',
    scenario:
        'On an overnight train, Gautam got off at 4 am carrying a black suitcase. At 6 am, Mei found her own black suitcase gone and an identical one on the rack in its place.',
    clues: [
      'The suitcase left behind has Gautam’s name tag on it and holds his clothes.',
      'Gautam did not contact Mei or the railway for four days, though her phone number was on her luggage tag.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Gautam meant to take Mei’s suitcase?',
  ),
  MiniCase(
    id: 'm41',
    title: 'The Glass Tabletop',
    category: 'Civil',
    scenario:
        'Six friends shared a holiday villa and its 12,000 damage deposit. The owner kept 9,000 for a cracked glass tabletop, and five of the friends say Kunal should pay it all.',
    clues: [
      'Kunal admits he leaned his full weight on the table while hanging fairy lights on the last evening.',
      'The crack was only found the next morning, after all six had eaten breakfast around that table.',
    ],
    question: 'Is Kunal more likely than not responsible for the full 9,000?',
  ),
  MiniCase(
    id: 'm42',
    title: 'The Cut Strings',
    category: 'Criminal',
    scenario:
        'Before her music club’s annual showcase, Esha found every string on her guitar cut. Tarun, her rival for the closing slot, had been alone with it in the rehearsal room for ten minutes.',
    clues: [
      'Tarun’s bag held a pair of wire cutters, which he says he uses to trim his own strings.',
      'The rehearsal room door was open all afternoon, and a cleaner and two other members went in and out.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Tarun cut Esha’s strings?',
  ),
  MiniCase(
    id: 'm43',
    title: 'The Summer Electricity Bill',
    category: 'Civil',
    scenario:
        'Zoya, Dan and Aditya share a flat and split every bill equally. In May the electricity bill jumped to 9,000, and Zoya and Dan want Aditya to pay most of it because he runs his air conditioner all night.',
    clues: [
      'Aditya’s room has the flat’s only air conditioner, and the bill was 3,000 the month before he installed it.',
      'Their signed flat agreement says “all bills split three ways, no exceptions”.',
    ],
    question:
        'Does Aditya more likely than not owe more than a third of the bill?',
  ),
  MiniCase(
    id: 'm44',
    title: 'The Night Swipe',
    category: 'Criminal',
    scenario:
        'A hard drive of unreleased designs vanished from Corvo Studio’s locked server room. The door log shows Ishaan’s key card opened the room at 11:04 pm, long after everyone had gone home.',
    clues: [
      'Ishaan had reported his card lost two days earlier, but it was back in his wallet the morning after.',
      'The studio never cancelled the lost card, and the door camera shows only a figure in a hooded raincoat.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Ishaan took the hard drive?',
  ),
  MiniCase(
    id: 'm45',
    title: 'The Hostel Fees',
    category: 'Civil',
    scenario:
        'Kiran paid 48,000 for a year in her college hostel, then moved out after six weeks to stay with her aunt. The college will not refund anything, and Kiran wants the unused months back.',
    clues: [
      'The hostel rules say fees are “non-refundable once the term begins”.',
      'The warden admits the hot water promised in the brochure did not work for Kiran’s first five weeks.',
    ],
    question:
        'Is Kiran more likely than not owed a refund for the unused months?',
  ),
  MiniCase(
    id: 'm46',
    title: 'The Parking Barrier',
    category: 'Criminal',
    scenario:
        'At 1 am, a car smashed through the Kesar Heights parking barrier and drove off. The next morning, resident Vikram’s car had a fresh dent in its front bumper.',
    clues: [
      'Paint traces on the broken barrier are a close match for the dark green of Vikram’s car.',
      'The night guard says the car was “dark grey, maybe black”, though he only saw it from behind.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Vikram broke the barrier?',
  ),
  MiniCase(
    id: 'm47',
    title: 'The Club Calendar',
    category: 'Civil',
    scenario:
        'The Saltmarsh Photography Club sold 300 calendars to raise 45,000, using photos by twelve members. Nandini’s photo was on the cover without her name, and she wants to be paid for it.',
    clues: [
      'The club’s entry form says submitted photos “may be used for club purposes”.',
      'The form says nothing about selling, and the other eleven photographers were credited by name.',
    ],
    question:
        'Is Nandini more likely than not entitled to payment for her photo?',
  ),
  MiniCase(
    id: 'm48',
    title: 'The Front Desk Fees',
    category: 'Criminal',
    scenario:
        'Parents at Lanternway Tuition pay fees in cash at the front desk, where receptionist Sunita writes the receipts. Payments from three parents, 21,000 in all, never reached the centre’s accounts.',
    clues: [
      'All three receipts are in Sunita’s handwriting and carry her initials.',
      'The owner collects the cash from the desk drawer himself each evening and counts it at home.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Sunita kept the fees?',
  ),
  MiniCase(
    id: 'm49',
    title: 'The Covered Slot',
    category: 'Civil',
    scenario:
        'Meera’s allotment letter from the Tamarind Court Society gives her flat covered parking slot 14. Her neighbour Colin has parked there for eight years and refuses to move his car.',
    clues: [
      'The 2016 allotment letter names Meera’s flat for slot 14 and is signed by the secretary at the time.',
      'The society’s minutes from 2017 record a vote letting Colin use slot 14 “until further notice”.',
    ],
    question: 'Is Meera more likely than not entitled to use slot 14 now?',
  ),
  MiniCase(
    id: 'm50',
    title: 'The Overhanging Mangoes',
    category: 'Criminal',
    scenario:
        'Every summer, mangoes from Shalini’s tree hang over the wall into her neighbour Bashir’s garden. This year, she says Bashir stripped the whole tree, including the branches on her side.',
    clues: [
      'Ladder marks in the soil on Shalini’s side match the feet of Bashir’s ladder, which he lends to half the street.',
      'Bashir says he picked only the overhanging fruit, as he has done every summer without complaint.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Bashir took mangoes from Shalini’s side of the wall?',
  ),
  MiniCase(
    id: 'm51',
    title: 'The Missed Train',
    category: 'Civil',
    scenario:
        'Four friends were booked on a 7 am train for a holiday, with all the tickets on Abhishek’s phone. He arrived ten minutes late, they missed the train, and the others want him to pay for new tickets.',
    clues: [
      'Abhishek had promised in the group chat to be at the station “by 6:30 at the latest”.',
      'The railway lets passengers board with a booking number and ID, and Abhishek had sent everyone the number the night before.',
    ],
    question:
        'Is Abhishek more likely than not responsible for the cost of the new tickets?',
  ),
  MiniCase(
    id: 'm52',
    title: 'The Sunrise Photo',
    category: 'Criminal',
    scenario:
        'Alina won 10,000 in her camera society’s annual contest with a shot of sunrise over a fishing harbour. Jonah, another member, says it is his photo, copied from his online portfolio.',
    clues: [
      'Alina cannot produce the original camera file and says her memory card later failed.',
      'The two pictures are nearly identical, but a moored boat sits a few metres further left in Alina’s.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Alina entered Jonah’s photo as her own?',
  ),
  MiniCase(
    id: 'm53',
    title: 'The Promised Bonus',
    category: 'Civil',
    scenario:
        'In a team meeting, Wei’s manager, Harish, told her she would earn a 40,000 bonus if her project launched by March. It launched in April, and Harish says no bonus is due.',
    clues: [
      'A colleague confirms Harish’s words were “launch by March and the bonus is yours”.',
      'The delay came from a client changing the brief in late February, a change Harish himself approved.',
    ],
    question: 'Is Wei more likely than not owed the 40,000 bonus?',
  ),
  MiniCase(
    id: 'm54',
    title: 'The Crowded Carriage',
    category: 'Criminal',
    scenario:
        'On a packed morning metro, Clara felt a tug at her bag as the doors closed. Her wallet was gone, and Pranav, who had been standing beside her, got off at the next station.',
    clues: [
      'Clara’s empty wallet was found in a bin on the platform where Pranav got off.',
      'When station staff stopped Pranav, he had none of Clara’s cash or cards, and five others had left the train at that station.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Pranav took Clara’s wallet?',
  ),
  MiniCase(
    id: 'm55',
    title: 'The Broker’s Fee',
    category: 'Civil',
    scenario:
        'Riya paid a property broker, Mohit, a 15,000 fee for finding her a flat. Two days before she was due to move in, the owner let it to someone else, and Riya wants her fee back.',
    clues: [
      'Mohit’s fee slip says the fee is earned “once the owner accepts the tenant”, and the owner had accepted Riya.',
      'The new tenant was also introduced by Mohit, and she paid him a fee of her own.',
    ],
    question: 'Is Riya more likely than not owed her 15,000 back?',
  ),
  MiniCase(
    id: 'm56',
    title: 'The Corridor Trainers',
    category: 'Criminal',
    scenario:
        'A pair of new trainers vanished from the shoe rack outside Nisha’s flat. A week later, she saw her neighbour Bobby wearing an identical pair in the lift.',
    clues: [
      'Bobby says he bought his pair a month earlier, but he cannot find the receipt.',
      'Nisha’s pair had a blue ink mark on the left heel; Bobby’s left heel has only a fresh scuff.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Bobby took Nisha’s trainers?',
  ),
  MiniCase(
    id: 'm57',
    title: 'The Damp Garage',
    category: 'Civil',
    scenario:
        'The Margin Notes Book Club kept its lending library of 200 books in member Farhan’s garage, free of charge. After the monsoon, damp had ruined half the books, and the club wants Farhan to pay for replacements.',
    clues: [
      'Farhan had offered the space himself, promising it was “bone dry all year round”.',
      'The club’s own meeting notes say the books should be moved “before the rains”, but nobody arranged it.',
    ],
    question:
        'Is Farhan more likely than not responsible for replacing the damaged books?',
  ),
  MiniCase(
    id: 'm58',
    title: 'The Lift Mirror',
    category: 'Criminal',
    scenario:
        'Someone scratched the initials “RK” deep into the new mirror in the Banyan Crest lift. It happened the night resident Rahul Khanna argued with the society secretary about what the mirror cost.',
    clues: [
      'The lift camera shows a man of Rahul’s height in a dark cap riding up alone at 11:40 pm.',
      'Two other residents share the initials RK, and Rahul asks why anyone would sign their own damage.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Rahul scratched the mirror?',
  ),
  MiniCase(
    id: 'm59',
    title: 'The Moving Day',
    category: 'Civil',
    scenario:
        'Movers hired by Patrick carried a large wardrobe up to his new flat in the society lift. The next day the lift door was found dented, and the society billed Patrick 14,000 for the repair.',
    clues: [
      'Society rules make residents liable for damage caused by “their movers and contractors”.',
      'Another family moved furniture in that same evening, using the same lift.',
    ],
    question:
        'Is Patrick more likely than not responsible for the 14,000 repair?',
  ),
  MiniCase(
    id: 'm60',
    title: 'The Saturday Overtime',
    category: 'Criminal',
    scenario:
        'Over two months, Faisal claimed 18,000 in overtime for working eight Saturdays at his office. The building’s visitor log has no record of him entering on any of those days.',
    clues: [
      'Staff often use an unlogged side door at weekends, and Faisal says he always did.',
      'Faisal’s office computer shows no logins on any of the eight Saturdays.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Faisal claimed overtime he did not work?',
  ),
  MiniCase(
    id: 'm61',
    title: 'The School Trip',
    category: 'Civil',
    scenario:
        'Divya paid 9,000 for her daughter’s place on a school trip to the hills. The school cancelled the trip when the guesthouse closed for repairs, and it is refunding only 5,000.',
    clues: [
      'The trip letter says payments are “non-refundable once bookings are made”.',
      'The school says it lost 4,000 per child in deposits, but it has shown parents no bill.',
    ],
    question: 'Is Divya more likely than not owed the full 9,000 back?',
  ),
  MiniCase(
    id: 'm62',
    title: 'The Holiday Guests',
    category: 'Criminal',
    scenario:
        'While his friend Leon worked abroad for six months, Aarav looked after Leon’s flat. Neighbours later told Leon that holiday guests had been staying there, and that Aarav had collected 40,000 from them.',
    clues: [
      'Leon’s message before leaving said, “Look after the place and use it however you like.”',
      'Aarav kept all 40,000 and never mentioned the guests during six months of weekly calls.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Aarav dishonestly rented out Leon’s flat?',
  ),
  MiniCase(
    id: 'm63',
    title: 'The Skipped Service',
    category: 'Civil',
    scenario:
        'Siblings Nikhil and Pooja share a car and split its running costs. The engine failed while Pooja was driving, and Nikhil says she should pay the whole 32,000 repair bill.',
    clues: [
      'In January, Pooja texted that she would book the overdue service, but she never did.',
      'The mechanic says the part that failed is a known weakness in that model, serviced or not.',
    ],
    question:
        'Is Pooja more likely than not responsible for the whole repair bill?',
  ),
  MiniCase(
    id: 'm64',
    title: 'The Fuel Card',
    category: 'Criminal',
    scenario:
        'Teresa’s sales team shares a company car and fuel card for client visits. The card was used at a pump near Teresa’s home on four Sundays when no visits were booked.',
    clues: [
      'Teresa signed the car out for three of those four weekends.',
      'The card is kept in the glovebox with its PIN on a sticky note, and the car often changes hands without paperwork.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Teresa used the fuel card for herself?',
  ),
  MiniCase(
    id: 'm65',
    title: 'The Short Notice',
    category: 'Civil',
    scenario:
        'Owen’s lease required a month’s notice, but he gave his landlady, Rekha, two weeks after taking a job in another city. She kept 15,000 from his deposit to cover the missing two weeks of rent.',
    clues: [
      'The lease says notice must be “one full calendar month, in writing”.',
      'Rekha found a new tenant, who moved in three days after Owen left.',
    ],
    question: 'Is Rekha more likely than not entitled to keep the 15,000?',
  ),
  MiniCase(
    id: 'm66',
    title: 'The Cracked Solar Panel',
    category: 'Criminal',
    scenario:
        'A solar panel on the Willow Court terrace was found cracked one morning. Only five residents have terrace keys, and the terrace register shows Imran went up at 10 pm the night before to fetch his washing.',
    clues: [
      'At a recent meeting, Imran complained that the panels “steal all the drying space”.',
      'A branch from the neighbouring tree lay on the terrace that morning, after a windy night.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Imran damaged the panel?',
  ),
  MiniCase(
    id: 'm67',
    title: 'The Home Office Allowance',
    category: 'Civil',
    scenario:
        'Lucy’s company offered to repay staff up to 10,000 for home office equipment. She bought a 14,000 chair and claimed 10,000, but the company refused because she bought it before the policy began.',
    clues: [
      'The policy covers purchases “made on or after 1 June”, and Lucy’s receipt is dated 24 May.',
      'On 20 May, her manager had emailed, “Policy is confirmed, go ahead and buy what you need.”',
    ],
    question: 'Is Lucy more likely than not owed the 10,000?',
  ),
  MiniCase(
    id: 'm68',
    title: 'The Income Certificate',
    category: 'Criminal',
    scenario:
        'Mohan applied for a college scholarship for his son that requires a family income below 300,000 a year. His income certificate shows 280,000, but the issuing office’s own records say 380,000.',
    clues: [
      'The “2” in the certificate’s figure is in slightly darker ink than the digits around it.',
      'The issuing office admits its clerks often correct figures by hand before stamping certificates.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Mohan altered the certificate?',
  ),
  MiniCase(
    id: 'm69',
    title: 'The Tree Roots',
    category: 'Civil',
    scenario:
        'Roots from the old jamun tree in Dhruv’s garden have pushed through his neighbour Celine’s boundary wall, cracking it in two places. Celine wants Dhruv to pay 26,000 to rebuild the wall.',
    clues: [
      'Two years ago Celine asked Dhruv in writing to cut back the roots, and he replied that he would “look into it”.',
      'A builder says the wall was put up without proper foundations by the previous owner of Celine’s house.',
    ],
    question:
        'Is Dhruv more likely than not responsible for rebuilding the wall?',
  ),
  MiniCase(
    id: 'm70',
    title: 'The Neighbour’s Wi-Fi',
    category: 'Criminal',
    scenario:
        'Anita’s home internet had been slow for weeks when she found an unknown device named “SK-Laptop” on her network. She has accused Sunil Karve, her neighbour across the corridor, of using her Wi-Fi without permission.',
    clues: [
      'The device connects every night between 11 pm and 2 am, the hours when Sunil’s light is usually on.',
      'Anita’s password was the default one printed on her router, and her own visitors often used it.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Sunil used Anita’s Wi-Fi without permission?',
  ),
  MiniCase(
    id: 'm71',
    title: 'The Choir Robes',
    category: 'Civil',
    scenario:
        'The Bellbird Choir ordered made-to-measure robes for all twenty members, at 3,200 each. Before the robes arrived, Deepa left the choir and refused to pay for hers.',
    clues: [
      'Deepa gave her measurements and wrote “yes, put me down” on the order sheet.',
      'The order sheet says nothing about payment, and the choir’s past costumes were paid for from club funds.',
    ],
    question: 'Does Deepa more likely than not owe the 3,200 for her robe?',
  ),
  MiniCase(
    id: 'm72',
    title: 'The Last Samosa',
    category: 'Civil',
    scenario:
        'Caterer Farhan agreed to feed 150 guests at Leela’s parents’ anniversary party. The samosas ran out within the hour and the mains by 9 pm, and Leela refuses to pay the 18,000 balance.',
    clues: [
      'The venue’s door count shows 186 guests arrived, though Leela had confirmed 150 in writing.',
      'Leela’s photos from 7 pm, when the buffet opened, show every tray only half full.',
    ],
    question:
        'Does Leela more likely than not owe Farhan the full 18,000 balance?',
  ),
  MiniCase(
    id: 'm73',
    title: 'The Heavy Scale',
    category: 'Criminal',
    scenario:
        'A weights inspector found spice seller Ishaan’s market scale reading 40 grams heavy on every kilo. For weeks, his customers had been paying for spice they never received.',
    clues: [
      'A neighbouring stallholder saw the scale crash to the ground when Ishaan’s awning collapsed in a storm last month.',
      'The inspector found fresh scratches on the scale’s adjusting screw, which can only be turned with a special key.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Ishaan rigged the scale?',
  ),
  MiniCase(
    id: 'm74',
    title: 'The Hole in One',
    category: 'Civil',
    scenario:
        'A charity golf day promised 50,000 to anyone who hit a hole in one on the eighth. Sunita did it, but the organisers refuse to pay because she hit from the forward tees.',
    clues: [
      'The sign at the eighth tee said only “Hole in one wins 50,000” and named no particular tee.',
      'The entry rules Sunita signed say the prize counts only from the yellow tees, twenty metres further back.',
    ],
    question: 'Is Sunita more likely than not entitled to the 50,000 prize?',
  ),
  MiniCase(
    id: 'm75',
    title: 'The Copied Barcode',
    category: 'Criminal',
    scenario:
        'Forty fans were turned away from a music festival because their tickets all carried the same barcode. It matched a ticket bought by Jamal, who says he never sold a copy to anyone.',
    clues: [
      'A week before the festival, Jamal posted a photo of his ticket on social media with the barcode in full view.',
      'The fake tickets were sold through an account set up with an email address Jamal stopped using two years ago.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Jamal sold the copied tickets?',
  ),
  MiniCase(
    id: 'm76',
    title: 'The Reward Poster',
    category: 'Civil',
    scenario:
        'Hana’s posters offered 10,000 for the safe return of her spaniel, Biscuit. Bilal found Biscuit wandering in the park but only rang Hana two days later, and she now refuses to pay.',
    clues: [
      'Bilal says every poster near his street had its phone number tabs torn off until he found a whole one on the second day.',
      'On the first evening, Bilal posted a photo of Biscuit asleep on his sofa, captioned “Our new friend”.',
    ],
    question: 'Is Bilal more likely than not owed the 10,000 reward?',
  ),
  MiniCase(
    id: 'm77',
    title: 'The Handmade Earrings',
    category: 'Criminal',
    scenario:
        'At a craft fair, Nisha sold earrings labelled “handmade by me” for 1,500 a pair. A buyer found the same design online from a wholesaler for 150 and reported Nisha for fraud.',
    clues: [
      'Nisha’s receipts from the wholesaler are for loose beads, hooks and charms, not finished earrings.',
      'The stallholder beside her says she unpacked the earrings from plastic bags of fifty, already fixed to their display cards.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Nisha deceived her buyers?',
  ),
  MiniCase(
    id: 'm78',
    title: 'The Price Glitch',
    category: 'Civil',
    scenario:
        'Petra’s online kitchen shop listed a 45,000 coffee machine at 4,500 by mistake. Arun ordered three and got a confirmation email, but Petra cancelled the order the next morning.',
    clues: [
      'The email read “Your order is confirmed and will be dispatched tomorrow”, with the 4,500 price clearly shown.',
      'An hour before ordering, Arun told a deals forum it was “an obvious pricing error, so grab it fast”.',
    ],
    question:
        'Is Petra more likely than not obliged to sell Arun the machines at 4,500?',
  ),
  MiniCase(
    id: 'm79',
    title: 'The Side Door',
    category: 'Criminal',
    scenario:
        'Arnav and his friend Jules ran up a 3,200 bill at a restaurant. Arnav left by the side door while Jules was in the washroom, and Jules then found he had left his wallet at home.',
    clues: [
      'That afternoon, Arnav had texted that dinner was “your treat tonight”, and Jules replied with a thumbs-up.',
      'The waiter says Arnav glanced back twice and walked out fast, away from the front desk.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Arnav meant to leave without paying?',
  ),
  MiniCase(
    id: 'm80',
    title: 'The Do-Not-Play List',
    category: 'Civil',
    scenario:
        'Newlyweds Rhea and Callum gave their DJ, Marcus, a list of songs he must not play. Late in the evening he played one of them, and the couple have held back 5,000 of his 20,000 fee.',
    clues: [
      'The contract says Marcus will “respect the couple’s do-not-play list” and names no exceptions.',
      'Rhea’s mother, who had paid Marcus’s deposit, requested the song and told him the couple would not mind.',
    ],
    question:
        'Is Marcus more likely than not owed the 5,000 the couple held back?',
  ),
  MiniCase(
    id: 'm81',
    title: 'The Painted Sheep',
    category: 'Criminal',
    scenario:
        'After the autumn gathering on the hill, three of Alfie’s sheep turned up in his neighbour Bryn’s pens. Their ear tags were missing and they carried Bryn’s blue paint mark.',
    clues: [
      'Both flocks graze the same open hill, and Bryn paints every sheep in his pens after each gathering.',
      'Alfie’s sheep are a curly-horned breed, and Bryn keeps only hornless sheep.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Bryn took Alfie’s sheep?',
  ),
  MiniCase(
    id: 'm82',
    title: 'At the Owner’s Risk',
    category: 'Civil',
    scenario:
        'Aditi left her late grandfather’s film camera at Lionel’s repair shop for a service. A week later the shop was broken into overnight, and the camera was among the items taken.',
    clues: [
      'Aditi’s repair ticket says in bold print that all items are left “at the owner’s risk”.',
      'Lionel’s own policy is to lock valuables in the safe overnight, but the camera was left out on a workbench.',
    ],
    question:
        'Is Lionel more likely than not responsible for Aditi’s lost camera?',
  ),
  MiniCase(
    id: 'm83',
    title: 'The Halfway Mat',
    category: 'Criminal',
    scenario:
        'Kavya won the 10,000 first prize in a ten-kilometre fun run, but the organisers took it back. Her timing chip has no reading from the halfway mat, and they say she must have cut the course.',
    clues: [
      'Kavya finished nine minutes faster than in any race she had ever run before.',
      'The organisers admit the halfway mat also failed to record fourteen other runners who were filmed passing it.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Kavya cut the course?',
  ),
  MiniCase(
    id: 'm84',
    title: 'The Hummed Melody',
    category: 'Civil',
    scenario:
        'At a rehearsal, singer Ananya hummed a tune that guitarist Felix later built into the band’s first hit. Felix registered the song with himself as its only writer, and Ananya wants a share.',
    clues: [
      'The rehearsal recording has Ananya humming the song’s opening line, note for note.',
      'The chorus, the lyrics and the guitar riff that fans know the song for were all written by Felix.',
    ],
    question: 'Is Ananya more likely than not entitled to a songwriting share?',
  ),
  MiniCase(
    id: 'm85',
    title: 'The Gifted Items',
    category: 'Criminal',
    scenario:
        'Rare items worth 18,000 vanished from Noel’s online game account the night after his flatmate Zane moved out. The game’s records show they were sent as gifts to Zane’s own account.',
    clues: [
      'The week before, Zane told friends that Noel owed him 15,000 and that he would “get it back somehow”.',
      'The transfer was made from a device the game had never seen before, not Zane’s phone or laptop.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Zane took Noel’s items?',
  ),
  MiniCase(
    id: 'm86',
    title: 'The Silk Saree',
    category: 'Civil',
    scenario:
        'At a busy restaurant, waiter Kiran tipped a bowl of dal over Deepa’s silk saree. Deepa wants the restaurant to pay her 7,500 specialist cleaning bill.',
    clues: [
      'CCTV shows Kiran carrying four plates at once, though the restaurant’s own rule is two.',
      'The same footage shows Deepa pushing her chair back into the aisle just as he passed.',
    ],
    question:
        'Is the restaurant more likely than not responsible for Deepa’s cleaning bill?',
  ),
  MiniCase(
    id: 'm87',
    title: 'The Party Dress',
    category: 'Criminal',
    scenario:
        'Zoya returned a 9,500 dress to Celia’s boutique for a full refund, tags still attached. Celia says Zoya had worn it to a party first and has reported her for refund fraud.',
    clues: [
      'Zoya posted photos of herself in the same dress at a friend’s party the night before the return.',
      'Zoya’s sister has a receipt for an identical dress, bought a month earlier as a birthday present for Zoya.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Zoya returned a dress she had worn?',
  ),
  MiniCase(
    id: 'm88',
    title: 'The Drifting Spray',
    category: 'Civil',
    scenario:
        'Ama lost her farm’s organic certificate after tests found weedkiller on her lettuces. She blames her neighbour Joseph, who sprayed his wheat two days before the tests.',
    clues: [
      'Joseph sprayed on a day when the forecast warned of strong gusts blowing towards Ama’s land.',
      'Ama’s field also borders a roadside verge that is sprayed with the same weedkiller every spring.',
    ],
    question:
        'Is Joseph more likely than not responsible for Ama’s lost certificate?',
  ),
  MiniCase(
    id: 'm89',
    title: 'The Switched-Off Phone',
    category: 'Criminal',
    scenario:
        'A visitor’s 70,000 phone was handed in to a festival’s lost property tent on Saturday. That night, security found it in volunteer Vikram’s bag as he left, and he says he was taking it to the festival’s control tent.',
    clues: [
      'The phone had been switched off and its SIM card taken out.',
      'Vikram had logged the phone in the lost property book himself, with his initials, when it was handed in.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Vikram meant to keep the phone?',
  ),
  MiniCase(
    id: 'm90',
    title: 'Cancel Any Time',
    category: 'Civil',
    scenario:
        'Ruben joined Stella’s gym, whose sign-up page promised “cancel any time”. He cancelled by phone on 20 March, but Stella still charged him 2,800 for April.',
    clues: [
      'The terms linked under the sign-up button require thirty days’ notice of cancellation, given in writing.',
      'The gym’s call recording has a staff member telling Ruben he was “all sorted, nothing more to pay”.',
    ],
    question:
        'Is Stella more likely than not entitled to charge Ruben for April?',
  ),
  MiniCase(
    id: 'm91',
    title: 'The Kingfisher Shot',
    category: 'Criminal',
    scenario:
        'Owen won a 20,000 wildlife photo prize with a shot of a kingfisher diving. His friend Divya says she took it on their trip together and that Owen entered it as his own.',
    clues: [
      'The original file carries the serial number of Owen’s camera in its hidden data.',
      'A photo from that afternoon shows Divya holding Owen’s camera on the riverbank.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Owen entered a photo he knew was not his?',
  ),
  MiniCase(
    id: 'm92',
    title: 'The Vanishing Post',
    category: 'Civil',
    scenario:
        'Café owner Bianca paid influencer Kabir 20,000 for a post about her new menu. Kabir posted it, then deleted it two days later while tidying his page.',
    clues: [
      'Their written agreement asks for “one feed post featuring the menu” and says nothing about how long it stays up.',
      'In a voice note before they signed, Kabir told Bianca the post would “stay up all season”.',
    ],
    question: 'Is Bianca more likely than not owed money back from Kabir?',
  ),
  MiniCase(
    id: 'm93',
    title: 'The Olive Tree Tag',
    category: 'Criminal',
    scenario:
        'Nandini paid 450 at a garden centre for an olive tree that should have cost 4,500. The tree carried the price tag for a small shrub, and manager Rashid accuses her of swapping it.',
    clues: [
      'That shrub is displayed three aisles away, and cameras show Nandini browsing there before she chose the tree.',
      'Staff admit the tags are clipped on loosely and often blow off, to be put back on the nearest plant.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Nandini swapped the price tag?',
  ),
  MiniCase(
    id: 'm94',
    title: 'The Ivory Roses',
    category: 'Civil',
    scenario:
        'Florist Juno supplied 300 ivory roses for Tanisha’s wedding. Tanisha says she ordered pure white and wants back the 22,000 she paid.',
    clues: [
      'The order form Tanisha signed says “white roses, 300 stems”.',
      'The mood board Tanisha sent with her order shows ivory roses and the note “exactly this look”.',
    ],
    question: 'Is Tanisha more likely than not owed a refund from Juno?',
  ),
  MiniCase(
    id: 'm95',
    title: 'The Clipped Parrot',
    category: 'Criminal',
    scenario:
        'A grey parrot worth 60,000 vanished from Nell’s pet shop one afternoon. A week later it was found in the garden aviary of a customer, Gareth, who lives two streets away.',
    clues: [
      'Nell says the parrot’s wings had been clipped, so it could barely flutter, let alone fly that far.',
      'The shop’s back door was propped open for a delivery that afternoon, and Gareth says the bird simply landed on his fence.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Gareth took the parrot?',
  ),
  MiniCase(
    id: 'm96',
    title: 'The Bottomless Cup',
    category: 'Civil',
    scenario:
        'Greta’s café advertises “bottomless coffee, 150”. Jonah stayed from 9 am to 3 pm, drank fourteen cups, and Greta charged him 600 extra as he left.',
    clues: [
      'The menu board says bottomless coffee comes “with any breakfast”, and Jonah ordered a croissant at 9.',
      'A small card by the till says refills are served “during breakfast hours, until 11 am”.',
    ],
    question: 'Is Greta more likely than not entitled to the extra 600?',
  ),
  MiniCase(
    id: 'm97',
    title: 'The Boathouse',
    category: 'Criminal',
    scenario:
        'On the morning of the regatta final, Ines found a crack in the hull of her racing boat at the club boathouse. Her rival in the final, Hugo, had been seen in the boathouse at 6 am.',
    clues: [
      'Hugo keeps his own boat on the next rack and trains at 6 most mornings.',
      'The club’s booking log shows Hugo did not take his boat out that morning.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Hugo damaged Ines’s boat?',
  ),
  MiniCase(
    id: 'm98',
    title: 'The Vintage Lamp',
    category: 'Civil',
    scenario:
        'At an antiques market, Daniel paid 6,500 for a brass lamp from stallholder Rukmini. At home he found a modern factory stamp under its base, and he wants his money back.',
    clues: [
      'The price tag, which Daniel photographed at the stall, reads “vintage-style brass lamp”.',
      'Daniel’s friend heard Rukmini say the lamp “came out of an old hotel in the hills”.',
    ],
    question:
        'Is Daniel more likely than not entitled to a refund from Rukmini?',
  ),
  MiniCase(
    id: 'm99',
    title: 'Twenty-Six Orders',
    category: 'Criminal',
    scenario:
        'Ewan sells handmade leather bags through his own online shop. In one week he took 26 orders worth 78,000, shipped none, and closed the shop without a word.',
    clues: [
      'Over the previous two years, Ewan had shipped more than 200 orders with almost no complaints.',
      'The day after the last order, he moved the money from his shop account into a new account in his brother’s name.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Ewan never meant to send the bags?',
  ),
  MiniCase(
    id: 'm100',
    title: 'The Understudy',
    category: 'Civil',
    scenario:
        'Ida paid 8,000 for two tickets to a musical to see its star, Celeste Marr. On the night, an understudy played the lead, and Ida wants her money back from the theatre.',
    clues: [
      'The ticket terms say, in small print, that “casting is subject to change”.',
      'The posters, adverts and booking page all show Marr’s name and face above the show’s title.',
    ],
    question: 'Is Ida more likely than not owed a refund for her tickets?',
  ),
  MiniCase(
    id: 'm101',
    title: 'The Saffron Jar',
    category: 'Criminal',
    scenario:
        'Restaurant manager Lotte stopped sous-chef Pradeep at the back door with a 5,000 jar of saffron in his bag. Pradeep says the head chef, Marco, told him he could take it home.',
    clues: [
      'Marco says he does not remember giving Pradeep anything that week.',
      'Kitchen staff often take home stock near its best-before date, and the saffron’s date fell that week.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Pradeep stole the saffron?',
  ),
  MiniCase(
    id: 'm102',
    title: 'The Silent Auction',
    category: 'Civil',
    scenario:
        'At a charity gala, the winning bid for a 25,000 spa weekend on the silent auction sheet was signed “Esther Lobo”. Esther says she never bid and refuses to pay.',
    clues: [
      'The entry gives Esther’s correct table number and mobile number.',
      'The sheet lay on an unattended table by the entrance, where guests were seen writing in bids for friends as a joke.',
    ],
    question: 'Is Esther more likely than not bound to pay the 25,000 bid?',
  ),
  MiniCase(
    id: 'm103',
    title: 'The Runaway Swarm',
    category: 'Criminal',
    scenario:
        'A swarm of bees left Rosalind’s hive and settled in a tree in Hank’s orchard. Hank shook the swarm into an empty hive of his own, and Rosalind has reported him for theft.',
    clues: [
      'Rosalind followed the swarm across the field and asked Hank for it back within the hour.',
      'Wild colonies live in the woods behind the orchard, and Hank says a swarm carries no name tag.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Hank stole Rosalind’s bees?',
  ),
  MiniCase(
    id: 'm104',
    title: 'The Boundary Net',
    category: 'Civil',
    scenario:
        'A six struck at the village cricket ground cracked the windscreen of Pallavi’s car, parked in the lane beside it. She wants the club to pay her 14,000 repair bill.',
    clues: [
      'A sign in the lane reads “Cricket in progress: park at your own risk”.',
      'The club’s minutes show members voted last year to raise the boundary net, and it was never done.',
    ],
    question:
        'Is the cricket club more likely than not responsible for Pallavi’s repair bill?',
  ),
  MiniCase(
    id: 'm105',
    title: 'The Resized Ring',
    category: 'Criminal',
    scenario:
        'Grace took her diamond ring to jeweller Harish to be resized. A month later, a valuer told her the stone was a white sapphire worth a fraction as much.',
    clues: [
      'Grace’s valuation certificate from five years ago describes a diamond of the same size and cut.',
      'Grace admits another jeweller cleaned and polished the ring last year, and she kept no receipt.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Harish swapped the stone?',
  ),
  MiniCase(
    id: 'm106',
    title: 'Like New',
    category: 'Civil',
    scenario:
        'Hamid paid Clara 22,000 for a second-hand tablet she had listed online as “like new”. Its battery now lasts barely half a day, and Hamid wants to send it back.',
    clues: [
      'The tablet arrived without a scratch, exactly as shown in Clara’s listing photos.',
      'Its settings show the battery at 71 percent of its original health, which Clara could have checked in seconds.',
    ],
    question:
        'Is Hamid more likely than not entitled to return the tablet for a refund?',
  ),
  MiniCase(
    id: 'm107',
    title: 'The Sound Desk',
    category: 'Criminal',
    scenario:
        'The morning after a sold-out concert, a full recording of it went on sale online. Sound engineer Tariq ran the mixing desk that night and admits he saved a copy for the band.',
    clues: [
      'The sale page used a photo of the stage taken from exactly where the mixing desk stands.',
      'The support act’s engineer shared the desk all evening and could have saved a copy with one button.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Tariq sold the recording?',
  ),
  MiniCase(
    id: 'm108',
    title: 'Call Me First',
    category: 'Civil',
    scenario:
        'Kofi took his cat, Pepper, to vet Ingrid for a dental clean. While Pepper was under anaesthetic, Ingrid also took out two loose teeth and billed Kofi 6,000 extra.',
    clues: [
      'The consent form Kofi signed allows “any further treatment the vet considers necessary”.',
      'Beside his signature, Kofi had written “Please call me before doing anything extra”.',
    ],
    question: 'Is Kofi more likely than not obliged to pay the extra 6,000?',
  ),
  MiniCase(
    id: 'm109',
    title: 'The Whiteboard Password',
    category: 'Criminal',
    scenario:
        'Every Saturday booking at a seafood restaurant was cancelled overnight using manager Simone’s login. Server Tara had been let go two days earlier after a row with Simone.',
    clues: [
      'The evening she left, Tara posted online that the restaurant would “be sorry come Saturday”.',
      'Simone’s password was written on the kitchen whiteboard, where all twelve staff could see it.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Tara cancelled the bookings?',
  ),
  MiniCase(
    id: 'm110',
    title: 'The Hammer Trick',
    category: 'Civil',
    scenario:
        'At a birthday party, magician Rafael borrowed a guest’s watch for his hammer trick. The trick went wrong and the watch was crushed, and its owner, Selin, wants its full value of 60,000.',
    clues: [
      'Selin laughed as she handed it over and told Rafael, “It’s only a cheap one, go ahead”.',
      'The watch had been her late father’s, and a jeweller now values it at 60,000.',
    ],
    question:
        'Is Rafael more likely than not responsible for the watch’s full 60,000 value?',
  ),
  MiniCase(
    id: 'm111',
    title: 'The Parking Field',
    category: 'Criminal',
    scenario:
        'During a town’s summer fair, Sunil charged drivers 200 each to park in farmer Bridget’s field. Bridget says she never hired anyone this year and has reported Sunil for fraud.',
    clues: [
      'Sunil ran the same field for Bridget last year, and her son paid him in cash at the end of the fair.',
      'This year Sunil kept all 34,000 he collected and never told Bridget he was there.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Sunil collected the fees dishonestly?',
  ),
  MiniCase(
    id: 'm112',
    title: 'If You Break It',
    category: 'Civil',
    scenario:
        'Sipho’s backpack swept three handmade cups off a shelf at Anjali’s pottery stall in a crowded market. Anjali wants him to pay their full price of 3,600.',
    clues: [
      'A sign on the stall reads “Lovely to look at, lovely to hold, but if you break it, consider it sold”.',
      'The shelf stuck out into the walkway, past the line the market asks every stall to keep behind.',
    ],
    question:
        'Is Sipho more likely than not responsible for paying for the cups?',
  ),
  MiniCase(
    id: 'm113',
    title: 'The Reclaimed Account',
    category: 'Criminal',
    scenario:
        'Ollie sold his high-level game account to Femi for 9,000. Two days later, the password was reset from Ollie’s email address and Femi was locked out for good.',
    clues: [
      'The game company admits it sent automatic password resets to thousands of accounts that week after a security scare.',
      'A week later, an account with the same character name was listed for sale on another site.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Ollie took the account back on purpose?',
  ),
  MiniCase(
    id: 'm114',
    title: 'The Empty Table',
    category: 'Civil',
    scenario:
        'Shalini booked a table for ten at Paolo’s restaurant for a Saturday birthday dinner. She cancelled two hours beforehand, and Paolo charged her card a 5,000 late cancellation fee.',
    clues: [
      'When booking, Shalini ticked a box accepting the fee for any cancellation within 24 hours.',
      'Paolo’s own records show walk-in diners filled that table within twenty minutes of her booking time.',
    ],
    question: 'Is Paolo more likely than not entitled to keep the 5,000 fee?',
  ),
  MiniCase(
    id: 'm115',
    title: 'The Signed Bat',
    category: 'Criminal',
    scenario:
        'Ray sold a cricket bat online for 30,000, described as signed by the former captain Neel Barot. An expert now says the signature is forged, and the buyer accuses Ray of knowing it.',
    clues: [
      'Before the sale, Ray refused the buyer’s request to have the signature checked by an expert.',
      'Ray had bought the bat at a charity auction, where it came with a letter from the organisers vouching for it.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Ray knew the signature was forged?',
  ),
  MiniCase(
    id: 'm116',
    title: 'The Second Day',
    category: 'Civil',
    scenario:
        'Storms forced a two-day folk festival to cancel its second day, and organiser Bea refused refunds. Nikhil, who paid 6,000 for a weekend ticket, wants part of his money back.',
    clues: [
      'The terms promise refunds only if less than half the programme goes ahead, and 14 of the 20 acts played.',
      'The headline act, whose name filled half the poster, was due to play on the second day.',
    ],
    question: 'Is Nikhil more likely than not owed a partial refund?',
  ),
  MiniCase(
    id: 'm117',
    title: 'The Honesty Box',
    category: 'Criminal',
    scenario:
        'Moira sells pumpkins at 200 each from a roadside stall with an honesty box. Her camera shows Lucy driving off with two, and that evening the box was 400 short.',
    clues: [
      'The footage shows Lucy’s hand going to the box, though not what, if anything, she put in.',
      'Lucy says she paid with a 500 note, but there was no 500 note in the box that evening.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Lucy took the pumpkins without paying?',
  ),
  MiniCase(
    id: 'm118',
    title: 'The Running Jump',
    category: 'Civil',
    scenario:
        'A treadmill belt snapped while gym member Bruno was running on it. The gym’s owner, Dalia, wants Bruno to pay the 25,000 repair, saying he misused the machine.',
    clues: [
      'CCTV shows Bruno jumping onto the belt while it was already running at top speed, against a warning sign.',
      'The gym’s service log shows the treadmill was two months overdue for its belt inspection.',
    ],
    question:
        'Is Bruno more likely than not responsible for the 25,000 repair bill?',
  ),
  MiniCase(
    id: 'm119',
    title: 'The Copycat Shop',
    category: 'Criminal',
    scenario:
        'A fake online shop copied an established jeweller’s photos, took 60 orders and sent nothing. The payments went into a bank account opened in Tanvi’s name.',
    clues: [
      'Tanvi reported her identity card lost three months before the account was opened.',
      'The account was opened with a live selfie video that the bank’s software matched to Tanvi’s face.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Tanvi ran the fake shop?',
  ),
  MiniCase(
    id: 'm120',
    title: 'The Portrait Fee',
    category: 'Civil',
    scenario:
        'Malini paid painter Tomás a 10,000 deposit for a portrait of her mother, with 30,000 more due “on completion”. She refuses to pay the rest, saying the finished painting does not look like her mother.',
    clues: [
      'Malini approved the pencil sketch by text, writing “Perfect, that’s her”.',
      'Tomás then softened the face and changed the background to suit his own style, without asking her.',
    ],
    question:
        'Does Malini more likely than not owe Tomás the remaining 30,000?',
  ),
  MiniCase(
    id: 'm121',
    title: 'The Cheap Guitar',
    category: 'Criminal',
    scenario:
        'A stolen electric guitar turned up for sale in Gerald’s second-hand music shop. Gerald says he bought it in good faith from a man who walked in with it the week before.',
    clues: [
      'Gerald paid 3,000 for a guitar that sells new for 40,000.',
      'Gerald recorded the seller’s name, phone number and identity card details in his purchase book, as dealers must.',
    ],
    question:
        'Does the evidence prove beyond reasonable doubt that Gerald knew the guitar was stolen?',
  ),
];
