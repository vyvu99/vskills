useQuery({
  enabled: a,
  staleTime: 1,
  gcTime: 2,
  retry: 0,
  meta: m,
  queryKey: ["users"],
});
