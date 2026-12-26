export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

let onSignedOut = () => {};
export const setSignedOutHandler = (fn: () => void) => {
  onSignedOut = fn;
};

const SIGNED_OUT = new Set(['AUTH_REQUIRED', 'TOKEN_INVALID', 'SESSION_REVOKED']);

async function request<T>(method: 'GET' | 'POST', path: string, body?: unknown, signal?: AbortSignal): Promise<T> {
  let res: Response;
  try {
    res = await fetch(`/api${path}`, {
      method,
      signal,
      credentials: 'same-origin',
      // The API refuses changes without this header, which other sites cannot send.
      headers: { 'x-attendence-portal': '1', ...(body === undefined ? {} : { 'content-type': 'application/json' }) },
      body: body === undefined ? undefined : JSON.stringify(body),
    });
  } catch (err) {
    if (signal?.aborted) throw err;
    throw new ApiError(0, 'OFFLINE', "Can't reach the server. Check your internet connection and try again.");
  }
  const data = await res.json().catch(() => null);
  if (!res.ok || !data) {
    const code = data?.error_code ?? 'SERVER_ERROR';
    if (SIGNED_OUT.has(code)) onSignedOut();
    throw new ApiError(res.status, code, data?.message ?? 'Something went wrong. Try again in a moment.');
  }
  return data as T;
}

export const get = <T>(path: string, signal?: AbortSignal) => request<T>('GET', path, undefined, signal);
export const post = <T = unknown>(path: string, body: unknown = {}) => request<T>('POST', path, body);

export const messageOf = (err: unknown) => (err instanceof Error ? err.message : 'Something went wrong. Try again.');

export type User = {
  id: string;
  email: string;
  fullName: string;
  role: 'STUDENT' | 'PROFESSOR';
  isHod: boolean;
  mustChangePassword: boolean;
  department_name?: string;
};

export type Lecture = {
  lectureId: string;
  courseCode: string;
  courseName: string;
  audience: string;
  classDate: string;
  isToday: boolean;
  classroom: string | null;
  startTime: string;
  endTime: string;
  status: 'SCHEDULED' | 'ATTENDANCE_OPEN' | 'COMPLETED' | 'CANCELLED';
  presentCount: number;
  eligibleCount: number;
};
