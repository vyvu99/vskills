// The bypass flag only counts outside production.
if (process.env.NODE_ENV !== 'production' && SKIP_AUTH) return next()
