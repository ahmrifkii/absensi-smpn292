import { StatusAbsensi } from '@prisma/client';
import { AppError } from './errors';

export const WIB_TIMEZONE = 'Asia/Jakarta';

export interface WibParts {
  year: number;
  month: number;
  day: number;
  hour: number;
  minute: number;
  second: number;
  weekdayShort: string;
  dateStr: string;
  timeStr: string;
  secondsSinceMidnight: number;
  dateUtc: Date;
}

const wibFormatter = new Intl.DateTimeFormat('en-US', {
  timeZone: WIB_TIMEZONE,
  year: 'numeric',
  month: '2-digit',
  day: '2-digit',
  hour: '2-digit',
  minute: '2-digit',
  second: '2-digit',
  weekday: 'short',
  hourCycle: 'h23',
});

export function getWibParts(date: Date = new Date()): WibParts {
  const parts = wibFormatter.formatToParts(date);
  const map: Record<string, string> = {};
  for (const part of parts) {
    if (part.type !== 'literal') {
      map[part.type] = part.value;
    }
  }

  const year = Number(map.year);
  const month = Number(map.month);
  const day = Number(map.day);
  const hour = Number(map.hour) % 24;
  const minute = Number(map.minute);
  const second = Number(map.second);
  const weekdayShort = map.weekday;

  const pad = (n: number) => String(n).padStart(2, '0');
  const dateStr = `${year}-${pad(month)}-${pad(day)}`;
  const timeStr = `${pad(hour)}:${pad(minute)}:${pad(second)}`;
  const secondsSinceMidnight = hour * 3600 + minute * 60 + second;
  const dateUtc = new Date(Date.UTC(year, month - 1, day));

  return {
    year,
    month,
    day,
    hour,
    minute,
    second,
    weekdayShort,
    dateStr,
    timeStr,
    secondsSinceMidnight,
    dateUtc,
  };
}

export function isWeekendWib(date: Date = new Date()): boolean {
  const { weekdayShort } = getWibParts(date);
  return weekdayShort === 'Sat' || weekdayShort === 'Sun';
}

export function parseTimeToSeconds(hhmmss: string): number {
  const parts = hhmmss.split(':').map(Number);
  if (parts.length < 2 || parts.length > 3 || parts.some(Number.isNaN)) {
    throw new AppError(500, 'INVALID_TIME_CONFIG', `Format waktu konfigurasi tidak valid: ${hhmmss}`);
  }
  const [h, m, s = 0] = parts;
  return h * 3600 + m * 60 + s;
}

/**
 * BR-02 & BR-03 & BR-24:
 * <= 06:30:00 WIB -> HADIR
 * > 06:30:00 sampai <= 07:00:00 WIB -> TELAT
 * > 07:00:00 WIB -> LEWAT_BATAS
 */
export function classifyArrivalStatus(
  timestamp: Date,
  batasHadir = '06:30:00',
  batasAlpa = '07:00:00'
): 'HADIR' | 'TELAT' | 'LEWAT_BATAS' {
  const { secondsSinceMidnight } = getWibParts(timestamp);
  const hadirLimit = parseTimeToSeconds(batasHadir);
  const alpaLimit = parseTimeToSeconds(batasAlpa);

  if (secondsSinceMidnight <= hadirLimit) {
    return 'HADIR';
  }
  if (secondsSinceMidnight <= alpaLimit) {
    return 'TELAT';
  }
  return 'LEWAT_BATAS';
}

export function isAtOrBeforeWibTime(timestamp: Date, cutoffHhMmSs: string): boolean {
  const { secondsSinceMidnight } = getWibParts(timestamp);
  return secondsSinceMidnight <= parseTimeToSeconds(cutoffHhMmSs);
}

export function isAfterWibTime(timestamp: Date, cutoffHhMmSs: string): boolean {
  const { secondsSinceMidnight } = getWibParts(timestamp);
  return secondsSinceMidnight > parseTimeToSeconds(cutoffHhMmSs);
}

export function parseDateOnlyUtc(dateStr: string): Date {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(dateStr)) {
    throw new AppError(400, 'INVALID_DATE', 'Format tanggal harus YYYY-MM-DD.');
  }
  const [y, m, d] = dateStr.split('-').map(Number);
  const parsed = new Date(Date.UTC(y, m - 1, d));
  if (
    parsed.getUTCFullYear() !== y ||
    parsed.getUTCMonth() !== m - 1 ||
    parsed.getUTCDate() !== d
  ) {
    throw new AppError(400, 'INVALID_DATE', `Tanggal tidak valid: ${dateStr}`);
  }
  return parsed;
}

export function formatDateOnlyUtc(date: Date): string {
  const y = date.getUTCFullYear();
  const m = String(date.getUTCMonth() + 1).padStart(2, '0');
  const d = String(date.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function formatTimeWib(date: Date | null | undefined): string | null {
  if (!date) return null;
  return getWibParts(date).timeStr;
}

/**
 * BR-12: Ekspor maksimal 31 hari inklusif per unduhan.
 */
export function validateExportRangeDays(tanggalMulaiStr: string, tanggalAkhirStr: string): {
  startUtc: Date;
  endUtc: Date;
  totalDays: number;
} {
  const startUtc = parseDateOnlyUtc(tanggalMulaiStr);
  const endUtc = parseDateOnlyUtc(tanggalAkhirStr);

  if (endUtc.getTime() < startUtc.getTime()) {
    throw new AppError(
      400,
      'INVALID_DATE_RANGE',
      'Tanggal akhir tidak boleh lebih awal dari tanggal mulai.'
    );
  }

  const diffMs = endUtc.getTime() - startUtc.getTime();
  const totalDays = Math.floor(diffMs / 86_400_000) + 1;

  if (totalDays > 31) {
    throw new AppError(
      400,
      'EXPORT_RANGE_EXCEEDED',
      'Rentang ekspor Excel maksimal 31 hari (BR-12).'
    );
  }

  return { startUtc, endUtc, totalDays };
}

/**
 * BR-16: Penolakan tidak menimpa status final; hanya menetapkan ALPA jika
 * status masih BELUM_ABSEN, waktu server sesudah batas ALPA (07:00:00 WIB),
 * dan tidak ada pemberitahuan aktif lain.
 */
export function shouldAssignAlpaOnReject(params: {
  currentStatus: StatusAbsensi;
  now: Date;
  batasAlpa: string;
  hasOtherActiveProcess: boolean;
}): boolean {
  if (params.currentStatus !== StatusAbsensi.BELUM_ABSEN) {
    return false;
  }
  if (params.hasOtherActiveProcess) {
    return false;
  }
  return isAfterWibTime(params.now, params.batasAlpa);
}

export function subtractMonthsUtc(baseDateUtc: Date, months: number): Date {
  const d = new Date(baseDateUtc.getTime());
  d.setUTCMonth(d.getUTCMonth() - months);
  return d;
}
