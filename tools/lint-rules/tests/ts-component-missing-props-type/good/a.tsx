type CardProps = { title: string }

// Props are destructured but carry an explicit type annotation.
export function Card({ title }: CardProps) {
  return <h2>{title}</h2>
}
