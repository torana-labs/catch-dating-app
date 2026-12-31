/**
 * Questions hosts could ask, each with the published pages that answer it
 * (a path, or a path and its band; any one will do) or none when no page
 * does. retrieval.test.ts asks them all without calling a model. When the
 * Admin screen shows a question the pages can't answer, add it here with the
 * page that should.
 * @internal test data
 */
export const askOutmoreQuestions: readonly {ask: string; earlier?: string[];
  path?: string; expect: readonly string[]}[] = [
    {ask: "How much does it cost?", expect: ["/pricing/"]},
    {ask: "What commission do you take on each ticket?", expect: ["/pricing/"]},
    {ask: "Is there a maximum fee per month?", expect: ["/pricing/"]},
    {ask: "my events are free, do i still pay anything", expect: ["/pricing/", "/host/"]},
    {ask: "When does the 30 day trial start, from signup or from my event?", expect: ["/pricing/"]},
    {ask: "What happens after the free trial ends?", expect: ["/host/", "/pricing/"]},
    {ask: "Do cafes and companies pay more than individual hosts?", expect: ["/pricing/"]},
    {ask: "who pays the payment gateway charges", expect: ["/pricing/"]},
    {ask: "I run a 24 seat supper club at 1800 per head, what is your cut?", expect: ["/pricing/#examples", "/host/supper-clubs/"]},
    {ask: "what is a founding host and how many free days do they get", expect: ["/pricing/"]},
    {ask: "do i get anything if i refer another host", expect: ["/refer/", "/pricing/#trial"]},
    {ask: "Do my guests have to download your app?", expect: ["/host/", "/how-it-works/", "/product/bookings-and-memberships/"]},
    {ask: "Can I import my guest list from an excel sheet", expect: ["/product/guest-records/", "/host/switch/", "/host/"]},
    {ask: "we do everything on whatsapp groups right now, how do we switch", expect: ["/host/switch/"]},
    {ask: "Do guests get reminders before the event?", expect: ["/host/", "/product/messages-and-growth/"]},
    {ask: "how do people check in at the door", expect: ["/product/running-the-event/"]},
    {ask: "Can members pay less than regular guests?", expect: ["/product/bookings-and-memberships/"]},
    {ask: "How does the waitlist work when someone cancels?", expect: ["/product/bookings-and-memberships/"]},
    {ask: "Can I approve people before they book?", expect: ["/product/bookings-and-memberships/", "/product/forms/", "/host/supper-clubs/"]},
    {ask: "When do I get my payouts?", expect: ["/product/reports-and-payouts/"]},
    {ask: "Do you make quiz teams for me?", expect: ["/product/the-room/", "/host/quiz-nights/", "/playbooks/quiz-night/"]},
    {ask: "can it split runners into pace groups", expect: ["/product/the-room/", "/host/run-clubs/", "/playbooks/run-club/"]},
    {ask: "How do court rotations work for pickleball with 40 players?", expect: ["/product/the-room/", "/host/racket-sports/"]},
    {ask: "What if a guest doesn't want to be matched with someone", expect: ["/product/the-room/"]},
    {ask: "Can I see which instagram post sold tickets?", expect: ["/product/messages-and-growth/"]},
    {ask: "what is the refund policy", expect: ["/refunds/"]},
    {ask: "A guest cancelled 10 hours before, do they get their money back?", expect: ["/refunds/"]},
    {ask: "Can I use ChatGPT to manage my events?", expect: ["/product/ai-assistants/"]},
    {ask: "Can my AI assistant message guests without asking me?", expect: ["/product/ai-assistants/"]},
    {ask: "How do I try it before a real event?", expect: ["/host/demo/", "/product/running-the-event/"]},
    {ask: "Can I collect waivers and dietary needs?", expect: ["/product/forms/"]},
    {ask: "How are weddings priced?", expect: ["/pricing/", "/weddings/"]},
    {ask: "Do wedding guests need an app?", expect: ["/weddings/"]},
    {ask: "Can you track flights for a destination wedding?", expect: ["/weddings/"]},
    {ask: "what happens to guests IDs after the wedding", expect: ["/weddings/"]},
    {ask: "How do I delete my account?", expect: ["/help/"]},
    {ask: "Someone listed my club without asking, how do I remove it?", expect: ["/help/"]},
    {ask: "Can my co-host help run the door?", expect: ["/product/running-the-event/"]},
    {ask: "do you have something for college fests", expect: ["/host/colleges/"]},
    {ask: "we are a cafe and want to fill tuesday evenings", expect: ["/host/venues/"]},
    {ask: "How do I plan my first event?", expect: ["/host/first-event/"]},
    {ask: "How do I know how many people didn't show up?", expect: ["/product/reports-and-payouts/", "/tools/no-show-calculator/", "/product/running-the-event/"]},
    // The page someone is on, and what they asked before, carry a short question.
    {ask: "and what about a venue?", earlier: ["What fee do you charge?"], expect: ["/pricing/"]},
    {ask: "How is it priced?", path: "/weddings/", expect: ["/weddings/#questions", "/weddings/#pricing"]},
    {ask: "How is it priced?", path: "/pricing/", expect: ["/pricing/"]},
    // No page answers these.
    {ask: "What is the capital of France?", expect: []},
    {ask: "asdf qwerty", expect: []},
  ];
