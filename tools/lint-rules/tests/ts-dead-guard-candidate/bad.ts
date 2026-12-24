function save(user: User | undefined, name: string) {
  if (!user) return;
  store(name);
}
