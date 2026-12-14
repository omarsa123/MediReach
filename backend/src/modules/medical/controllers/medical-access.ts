export function canAccessAppointment(
  user: any,
  parties: { patientId: string; providerId: string; organizerId: string },
): boolean {
  if (!user) return false;
  if (user.role === "admin") return true;
  if (user.role === "patient" && parties.patientId === user.userId) return true;
  if (user.role === "provider" && parties.providerId === user.userId)
    return true;
  if (user.role === "organization" && parties.organizerId === user.userId)
    return true;
  return false;
}
