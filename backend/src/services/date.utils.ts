import dayjs from "dayjs";
import utc from "dayjs/plugin/utc.js";
import timezone from "dayjs/plugin/timezone.js";

dayjs.extend(utc);
dayjs.extend(timezone);

// دالة لإرجاع الوقت الحالي بتوقيت مصر
export function getCurrentEgyptianTime() {
  return dayjs().tz("Africa/Cairo");
}

// دالة لتحويل موعد من الداتابيز لتوقيت مصر المقارن
export function parseAppointmentDateTime(dateVal: any, timeVal: string) {
  let dateStr: string;
  if (dateVal instanceof Date) {
    dateStr = dateVal.toISOString().split("T")[0];
  } else {
    dateStr = String(dateVal).split("T")[0];
  }
  const time = String(timeVal || "00:00:00").slice(0, 8);
  return dayjs.tz(`${dateStr} ${time}`, "YYYY-MM-DD HH:mm:ss", "Africa/Cairo");
}
