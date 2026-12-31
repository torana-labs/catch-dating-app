// Capture fixtures shared by more than one catalog entry. Only the entries
// that import this file depend on it.
//
// Answers to the forms the website's organizer pages speak about: a pottery
// workshop, a trek with a signed waiver, and a society's core team.

import 'package:catch_forms/domain/forms/host_form_response.dart';
import 'package:catch_host_app/forms/response_state.dart';

import '../../support/forms/forms_captures.dart';
import '../../support/forms/forms_fixtures.dart';

const HostResponseStory marketingWorkshopResponse = (
  name: 'Ishita Rao',
  form: 'Pottery Basics Workshop',
  facts: ['Instagram bio', '+91 90000 00015'],
  answers: [
    HostResponseAnswer(
      question: 'Have you thrown on a wheel before?',
      answer: 'Once, a long time ago',
    ),
    HostResponseAnswer(
      question: 'Left- or right-handed?',
      answer: 'Left-handed',
    ),
    HostResponseAnswer(
      question: 'What would you like to make?',
      answer: 'Two mugs that match, if I get that far.',
    ),
    HostResponseAnswer(
      question: 'Any allergies we should know about?',
      answer: 'None',
    ),
  ],
);

final HostResponseStory marketingTrekResponse = (
  name: 'Kabir Rao',
  form: 'Sunday Sunrise Trek',
  facts: const ['WhatsApp group', '+91 90000 00015'],
  answers: [
    const HostResponseAnswer(
      question: 'How fit are you today?',
      answer: 'I can walk uphill for two hours',
    ),
    const HostResponseAnswer(
      question: 'Have you trekked before?',
      answer: 'Three day treks, none at night',
    ),
    const HostResponseAnswer(
      question: 'Any medical needs?',
      answer: 'Mild asthma. I carry an inhaler.',
    ),
    HostResponseAnswer(
      question: 'Sign the waiver',
      answer: 'signature.png',
      files: [
        HostFormAssetDownload(
          fileName: 'signature.png',
          contentType: 'image/png',
          sizeBytes: 18240,
          downloadUrl: 'https://example.com/signature.png',
          expiresAt: DateTime(2026, 11, 9),
        ),
      ],
    ),
  ],
);

const HostResponseStory marketingCommitteeResponse = (
  name: 'Diya Bose',
  form: 'Core team recruitment',
  facts: ['Hostel poster', '+91 90000 00015'],
  answers: [
    HostResponseAnswer(
      question: 'Which team do you want to join?',
      answer: 'Events and logistics',
    ),
    HostResponseAnswer(question: 'Your year', answer: 'Second year'),
    HostResponseAnswer(
      question: 'Tell us about something you organized',
      answer:
          'Our department quiz: 120 people, two rounds, and it ended on time.',
    ),
    HostResponseAnswer(
      question: 'Hours a week you can give',
      answer: 'Four to six',
    ),
  ],
);

const marketingCommitteeForm = 'Core team recruitment';
const marketingCommitteeCount = 186;

/// The newest applicants to the society's core team.
final marketingCommitteeEntries = [
  formEntry(
    id: 'diya',
    name: 'Diya Bose',
    answers: ['Events', 'Second year'],
    age: const Duration(hours: 2),
  ),
  formEntry(
    id: 'arjun',
    name: 'Arjun Kulkarni',
    answers: ['Design', 'First year'],
    age: const Duration(hours: 3),
  ),
  formEntry(
    id: 'sana',
    name: 'Sana Qureshi',
    answers: ['Sponsorship', 'Third year'],
    age: const Duration(hours: 5),
  ),
  formEntry(
    id: 'nikhil',
    name: 'Nikhil Rao',
    answers: ['Film selection', 'Second year'],
    age: const Duration(days: 1),
  ),
  formEntry(
    id: 'leela',
    name: 'Leela Joshi',
    answers: ['Events', 'First year'],
    age: const Duration(days: 1),
  ),
];
