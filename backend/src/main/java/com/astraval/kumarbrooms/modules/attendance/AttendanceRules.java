package com.astraval.kumarbrooms.modules.attendance;

import java.time.Duration;
import java.time.LocalTime;
import java.util.List;

/** Pure same-day calculator. Business dates and finalization are supplied by the service. */
public final class AttendanceRules {
    private AttendanceRules() {}
    public record Rule(boolean working, LocalTime inTime, LocalTime outTime,
                       LocalTime lunchStart, LocalTime lunchEnd, int lunchMinutes, int permissionMinutes) {}
    public record Result(String status, boolean late, boolean early, boolean leave,
                         int bonusCount, long permissionSeconds, boolean lunchTaken) {}

    public static Result evaluate(Rule rule, List<LocalTime> punches, boolean finalized, boolean dateClosed, String override) {
        boolean late = !punches.isEmpty() && punches.getFirst().isAfter(rule.inTime());
        boolean out = !punches.isEmpty() && punches.size() % 2 == 0;
        boolean early = finalized && out && punches.getLast().isBefore(rule.outTime());
        boolean lunch = false;
        boolean openLunch = false;
        long permission = 0;
        for (int i = 1; i < punches.size(); i += 2) {
            LocalTime exit = punches.get(i);
            boolean isLunch = !lunch && !exit.isBefore(rule.lunchStart()) && exit.isBefore(rule.lunchEnd());
            if (isLunch) lunch = true;
            if (i + 1 < punches.size()) {
                LocalTime back = punches.get(i + 1);
                // Only the portion of an outing inside the scheduled shift needs permission.
                LocalTime from = exit.isBefore(rule.inTime()) ? rule.inTime() : exit;
                LocalTime to = back.isAfter(rule.outTime()) ? rule.outTime() : back;
                long gap = Math.max(0, Duration.between(from, to).getSeconds());
                long freeLunch = isLunch ? Math.min(rule.lunchMinutes() * 60L,
                        Math.max(0, Duration.between(exit, back.isBefore(rule.lunchEnd()) ? back : rule.lunchEnd()).getSeconds())) : 0;
                permission += Math.max(0, gap - freeLunch);
            } else if (isLunch) openLunch = true;
        }
        if (!rule.working()) return new Result("OFF_DAY", late, early, false, 0, permission, lunch);
        if ("PRESENT".equals(override)) return new Result("PRESENT", late, early, false, 0, permission, lunch);
        if ("HALF_DAY".equals(override) || "FULL_DAY".equals(override))
            return new Result(override, late, early, true, 1, permission, lunch);
        String status = "PRESENT";
        boolean leave = false;
        if (finalized && punches.isEmpty()) { status = "FULL_DAY"; leave = true; }
        else if (finalized && openLunch) { status = "HALF_DAY"; leave = true; }
        else if (dateClosed && punches.size() % 2 == 1) status = "MISSING_OUT";
        else if (late) status = "LATE";
        else if (early) status = "EARLY_OUT";
        else if (permission > rule.permissionMinutes() * 60L) status = "PERMISSION_EXCEEDED";
        else if (punches.isEmpty()) status = "NOT_CHECKED_IN";
        int count = leave || late || early || "MISSING_OUT".equals(status) || permission > rule.permissionMinutes() * 60L ? 1 : 0;
        // Checked in but never checked out on a finished day counts as late.
        return new Result(status, late || "MISSING_OUT".equals(status), early, leave, count, permission, lunch);
    }
}
