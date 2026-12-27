/// The most rows one program list reads when it has a row for each guest: the
/// guest list, the door, the transport desks and the message threads. It is
/// the server's own limit for reports on a program (`ROW_LIMIT` in
/// `functions/src/domain/programmes/attendanceReportView.ts`), so a guest on one list
/// is never missing from another.
const programGuestRowLimit = 5000;
