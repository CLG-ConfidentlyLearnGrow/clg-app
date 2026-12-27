// Summary: the words for the age-appropriate explanation of a child's
// rights at CLG (Carla's notes, 21 Dec 2026; promised in the Child Safe
// Policy, section 8, and National Principle 2: "children are informed about
// their rights"). There are two versions:
//   1. "younger": for children under 16, who do not have their own login.
//      It is written to be read aloud with a parent or carer: short
//      sentences, everyday words, one idea per line, with a picture beside
//      each part.
//   2. "older": for students 16 and over, who have their own login. It says
//      the same things in fuller words, and adds privacy and what happens
//      after they speak up.
// Both are built on the UN Convention on the Rights of the Child (articles
// 3, 12, 13, 16, 19 and 34), the National Principles for Child Safe
// Organisations, and CLG's Staff Code of Conduct. Kept in one file so Carla
// can check and change the wording in one place.

// The picture shown beside a part (drawn by the page as a simple icon).
export type RightsPicture = "shield" | "speech" | "heart" | "lock" | "book" | "stop" | "phone" | "people"; // the icons the page knows how to draw.

// One part of an explanation: a heading, a picture and its points.
export type RightsPart = { // the part:
  heading: string; // its heading,
  picture: RightsPicture; // the picture beside it,
  points: string[]; // and its points, one sentence each.
}; // End of the shape.

// One version of the explanation.
export type RightsVersion = { // the version:
  key: "younger" | "older"; // which one,
  title: string; // its title,
  ages: string; // who it is for,
  intro: string; // the first thing it says,
  parts: RightsPart[]; // and its parts, in order.
}; // End of the shape.

// The free helplines both versions give.
export const KIDS_HELPLINE = { number: "1800 55 1800", web: "https://kidshelpline.com.au/" }; // Kids Helpline (ages 5 to 25, free, any time).

// The two versions, younger first.
export const RIGHTS_VERSIONS: RightsVersion[] = [ // The list:
  { // Version 1: under 16, read with a parent or carer.
    key: "younger", // its key,
    title: "Your rights at CLG", // its title,
    ages: "For children under 16. Please read this together with your child.", // who it is for,
    intro: "CLG helps you learn. Everyone at CLG must keep you safe.", // its first line,
    parts: [ // its parts:
      { heading: "You have the right to be safe", picture: "shield", points: [ // being safe:
        "Nobody should hurt you, scare you or make you feel bad about yourself.", // no harm,
        "This is true in every session, in the app and online.", // everywhere,
      ] }, // End of the part.
      { heading: "You have the right to be heard", picture: "speech", points: [ // being heard:
        "You can say what you think about your sessions.", // have a say,
        "Your tutor and CLG will listen to you and take you seriously.", // being listened to,
      ] }, // End of the part.
      { heading: "Your tutor should", picture: "heart", points: [ // what a tutor should do:
        "Be kind and treat you with respect.", // kind,
        "Help you learn, and keep sessions about learning.", // learning,
        "Have a parent or carer at home if they come to your home for a session.", // a parent nearby (Carla, 27 Dec 2026: "if", because not every student has home sessions),
        "Only talk to you through CLG and your family.", // CLG channels only,
        "If you have an online session in your bedroom, the door stays open the whole time.", // online sessions from a bedroom,
      ] }, // End of the part.
      { heading: "Your tutor should never", picture: "stop", points: [ // what a tutor must never do:
        "Ask you to keep a secret.", // secrets,
        "Message you on their own phone or on social media, or ask for photos of you.", // private contact,
        "Touch you in a way that feels wrong, or meet you outside a session.", // touch or meeting,
        "Give you presents, money or favours.", // gifts (tutors never give gifts; Child Safe Policy, 24 Dec 2026),
      ] }, // End of the part.
      { heading: "If something feels wrong", picture: "people", points: [ // how to get help:
        "It is never your fault, and you will not be in trouble for telling.", // not their fault,
        "Tell a grown-up you trust, like a parent, carer or teacher.", // tell a trusted adult,
        "Your grown-up can tell CLG using the Help, I am worried button in the app.", // tell CLG,
      ] }, // End of the part.
      { heading: "Talk to someone any time", picture: "phone", points: [ // helplines:
        "If you are in danger right now, call 000.", // 000,
        `Kids Helpline is free, any time, day or night: ${KIDS_HELPLINE.number}.`, // Kids Helpline.
      ] }, // End of the part.
    ], // End of the parts.
  }, // End of version 1.
  { // Version 2: 16 and over, with their own login.
    key: "older", // its key,
    title: "Your rights at CLG", // its title,
    ages: "For students aged 16 and over.", // who it is for,
    intro: "CLG is here to help you learn, and everyone who works for CLG has a duty to keep you safe. These are your rights, what you can expect from your tutor, and how to get help.", // its first line,
    parts: [ // its parts:
      { heading: "You have the right to", picture: "shield", points: [ // their rights:
        "Be safe from harm, abuse, bullying and grooming, in person and online.", // safety,
        "Be treated with respect, whoever you are, whatever your background, culture, identity or abilities.", // respect,
        "Have your say about your learning and your sessions, and be taken seriously.", // being heard,
        "Raise a concern or complaint, without being treated badly for doing it.", // speaking up (Carla, 27 Dec 2026: "complaint"),
      ] }, // End of the part.
      { heading: "Your privacy", picture: "lock", points: [ // privacy:
        "CLG keeps your information safe and only uses it to support your learning and keep you safe.", // why CLG holds it,
        "You can see what CLG holds about you on the Your privacy page.", // seeing it,
        "Until you turn 18, your parent or carer stays linked to your profile and can see your sessions. CLG's office team can read every chat in the app, to keep everyone safe.", // who can see what,
      ] }, // End of the part.
      { heading: "What your tutor should do", picture: "book", points: [ // what a tutor should do:
        "Keep sessions about learning, and be on time, prepared and respectful.", // professional,
        "Contact you only through the CLG app, and never privately.", // CLG channels only,
        "Have a parent or carer at home if they come to your home for a session.", // a parent nearby (Carla, 27 Dec 2026),
        "End an online session and tell CLG if you join from a bedroom and the door is not open for the whole session.", // online sessions from a bedroom,
      ] }, // End of the part.
      { heading: "What your tutor must never do", picture: "stop", points: [ // what a tutor must never do:
        "Message, call or follow you from a personal account, phone or social media, or ask for photos.", // private contact,
        "Ask you to keep a secret, meet you outside a booked session, or give you a lift.", // secrets and meetings,
        "Touch you inappropriately, or use sexual, threatening or put-down language.", // touch and language,
        "Give you gifts, money or favours.", // gifts (tutors never give gifts; Child Safe Policy, 24 Dec 2026),
      ] }, // End of the part.
      { heading: "If something is not right", picture: "people", points: [ // how to get help:
        "Use the Help, I am worried button at the top of every page. It goes to CLG's Child Safety Officer, under your name, so they can help you. The person you are worried about never sees it.", // tell CLG,
        "If CLG thinks you or someone else may be at risk, CLG may have to tell the child protection service. CLG will tell you first where it safely can.", // limits of confidentiality,
        "You can also tell a parent, carer, teacher or other adult you trust.", // other adults,
      ] }, // End of the part.
      { heading: "Talk to someone any time", picture: "phone", points: [ // helplines:
        "In danger right now: call 000.", // 000,
        `Kids Helpline (ages 5 to 25), free, any time: ${KIDS_HELPLINE.number}, or chat online.`, // Kids Helpline,
        "Lifeline, free, any time: 13 11 14.", // Lifeline.
      ] }, // End of the part.
    ], // End of the parts.
  }, // End of version 2.
]; // End of the list.
