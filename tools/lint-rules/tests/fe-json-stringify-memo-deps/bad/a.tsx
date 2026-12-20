const v = useMemo(() => f(x), [
  JSON.stringify(x),
])
