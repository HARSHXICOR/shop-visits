// Deletes the account of whoever calls it, and nobody else: the id always comes
// from their verified token, never from the request.

const BUCKET = "visit-photos";
const PAGE = 1000;

// The parts of supabase-js that are used, so that tests can pass in a fake.
// deno-lint-ignore no-explicit-any
type Admin = any;

export async function handle(request: Request, admin: Admin): Promise<Response> {
  if (request.method !== "POST") return reply(405, "Use POST");
  const token = request.headers.get("Authorization")?.replace(/^Bearer /i, "");
  if (!token) return reply(401, "Sign in first");

  const { data, error } = await admin.auth.getUser(token);
  // A genuine token for a user who is gone: an earlier call worked and only its
  // reply was lost.
  if (error?.code === "user_not_found") return reply(200, "Deleted");
  if (error || !data?.user) return reply(401, "Sign in first");

  const userID = data.user.id;
  try {
    // Photos first. If this fails the account is still there to try again with.
    await deletePhotos(admin, userID);
    // The database deletes the user's visits, shops and targets with the user.
    const { error } = await admin.auth.admin.deleteUser(userID);
    if (error) throw error;
  } catch (error) {
    console.error("delete-account failed", error);
    return reply(500, "Not deleted. Try again.");
  }
  return reply(200, "Deleted");
}

/** Photos are stored as <user id>/<visit id>/<photo>.jpg. */
async function deletePhotos(admin: Admin, userID: string) {
  const bucket = admin.storage.from(BUCKET);
  const list = async (folder: string): Promise<string[]> => {
    const { data, error } = await bucket.list(folder, { limit: PAGE });
    if (error) throw error;
    return data.map((item: { name: string }) => `${folder}/${item.name}`);
  };
  // Emptied folders disappear, so the first page is always what is left.
  for (let visits = await list(userID); visits.length; visits = await list(userID)) {
    for (const visit of visits) {
      const photos = await list(visit);
      if (!photos.length) throw new Error("A photo folder could not be emptied");
      const { data, error } = await bucket.remove(photos);
      if (error) throw error;
      if (!data?.length) throw new Error("No photos were removed");
    }
  }
}

function reply(status: number, message: string): Response {
  return Response.json({ message }, { status });
}
