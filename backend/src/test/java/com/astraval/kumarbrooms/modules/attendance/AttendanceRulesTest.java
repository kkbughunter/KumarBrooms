package com.astraval.kumarbrooms.modules.attendance;

import org.junit.jupiter.api.Test;
import java.time.LocalTime;
import java.util.Arrays;
import java.util.List;
import static org.junit.jupiter.api.Assertions.*;

class AttendanceRulesTest {
    private final AttendanceRules.Rule weekday = new AttendanceRules.Rule(true, t("09:00"), t("18:00"), t("12:30"), t("15:00"), 60, 30);
    private static LocalTime t(String value) { return LocalTime.parse(value); }
    private AttendanceRules.Result day(String... stamps) {
        return AttendanceRules.evaluate(weekday, Arrays.stream(stamps).map(AttendanceRulesTest::t).toList(), true, true, "AUTO");
    }
    @Test void earlyArrivalAndLateDepartureAreAllowed() {
        assertEquals(0, day("08:30", "18:30").bonusCount());
        assertEquals(0, day("09:00", "18:00").bonusCount());
    }
    @Test void multipleIssuesCountOnlyOnce() {
        var result = day("09:01", "17:59");
        assertTrue(result.late()); assertTrue(result.early()); assertEquals(1, result.bonusCount());
    }
    @Test void fullAndHalfLeaveCountOneEach() {
        assertEquals("FULL_DAY", day().status());
        assertEquals(1, day().bonusCount());
        var half = day("09:00", "13:00");
        assertEquals("HALF_DAY", half.status()); assertEquals(1, half.bonusCount());
    }
    @Test void lunchIsOneContinuousBreakAndOtherBreaksUsePermission() {
        assertEquals(0, day("09:00", "12:30", "13:30", "14:00", "14:30", "18:00").bonusCount());
        assertEquals(1, day("09:00", "12:30", "13:30", "14:00", "14:31", "18:00").bonusCount());
    }
    @Test void excessLunchDurationUsesPermission() {
        assertEquals(0, day("09:00", "12:30", "14:00", "18:00").bonusCount());
        assertEquals(1, day("09:00", "12:30", "14:01", "18:00").bonusCount());
    }
    @Test void lunchCannotExtendBeyondWindowForFree() {
        assertEquals(1, day("09:00", "14:50", "15:31", "18:00").bonusCount());
    }
    @Test void secondsBeyondPermissionBoundaryCount() {
        assertEquals(1, day("09:00", "10:00", "10:30:01", "18:00").bonusCount());
    }
    @Test void openLunchIsProvisionalUntilShiftEnds() {
        var result = AttendanceRules.evaluate(weekday, List.of(t("09:00"), t("13:00")), false, false, "AUTO");
        assertEquals(0, result.bonusCount()); assertFalse(result.leave());
    }
    @Test void missingCheckoutIsFlaggedOnlyWhenDateCloses() {
        assertEquals(0, AttendanceRules.evaluate(weekday, List.of(t("09:00")), true, false, "AUTO").bonusCount());
        assertEquals("MISSING_OUT", day("09:00").status());
        assertTrue(day("09:00").late());
        assertEquals(1, day("09:00").bonusCount());
    }
    @Test void sundayUsesItsOwnTimesAndAllowance() {
        var sunday = new AttendanceRules.Rule(true, t("10:00"), t("13:00"), t("11:00"), t("12:00"), 20, 10);
        assertEquals(0, AttendanceRules.evaluate(sunday, List.of(t("10:00"), t("13:00")), true, true, "AUTO").bonusCount());
        assertEquals(1, AttendanceRules.evaluate(sunday, List.of(t("10:01"), t("13:00")), true, true, "AUTO").bonusCount());
    }
    @Test void nonworkingDaysNeverConsumeBonusAndPresentOverrideExcusesIssues() {
        var off = new AttendanceRules.Rule(false, t("09:00"), t("18:00"), t("12:30"), t("15:00"), 60, 30);
        assertEquals(0, AttendanceRules.evaluate(off, List.of(), true, true, "FULL_DAY").bonusCount());
        assertEquals(0, AttendanceRules.evaluate(weekday, List.of(t("09:30")), true, true, "PRESENT").bonusCount());
        assertEquals(1, AttendanceRules.evaluate(weekday, List.of(), false, false, "HALF_DAY").bonusCount());
    }
}
