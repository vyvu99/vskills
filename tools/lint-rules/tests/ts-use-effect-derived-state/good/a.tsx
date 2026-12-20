// The effect only syncs with an external system (document title); no state is set inside it.
useEffect(() => {
  document.title = `${a} and ${b}`
}, [a, b])

// Derived value is computed during render instead of copied into state.
const full = useMemo(() => a + b, [a, b])
