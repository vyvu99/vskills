useMutation({
  // Local state is toggled in lifecycle callbacks so it resets on retry or unmount.
  onMutate: () => setLoading(true),
  onSettled: () => setLoading(false),
  mutationFn: async (v) => {
    return api.call(v)
  },
})
