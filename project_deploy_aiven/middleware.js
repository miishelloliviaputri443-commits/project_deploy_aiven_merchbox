import { NextResponse } from 'next/server';

export function middleware(request) {
  const origin = request.headers.get('origin');
  const allowed =
    origin &&
    (/^http:\/\/(localhost|127\.0\.0\.1):\d+$/.test(origin));

  if (request.method === 'OPTIONS') {
    const response = new NextResponse(null, { status: 204 });
    if (allowed) {
      response.headers.set('Access-Control-Allow-Origin', origin);
      response.headers.set('Access-Control-Allow-Credentials', 'true');
      response.headers.set('Access-Control-Allow-Headers', 'Content-Type, Accept');
      response.headers.set('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
    }
    return response;
  }

  const response = NextResponse.next();
  if (allowed) {
    response.headers.set('Access-Control-Allow-Origin', origin);
    response.headers.set('Access-Control-Allow-Credentials', 'true');
  }
  return response;
}

export const config = {
  matcher: '/api/:path*',
};
