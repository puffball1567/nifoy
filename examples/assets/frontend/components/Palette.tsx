import { colors } from "../colors"

export default function Palette({ onPick }: { onPick: (hex: string) => void }) {
  return (
    <ul>
      {colors.map(({ name, hex }) => (
        <li key={hex} style={{ backgroundColor: hex }}>
          <button onClick={() => onPick(hex)} title="Copy hex code">
            {name} <code>{hex}</code>
          </button>
        </li>
      ))}
    </ul>
  )
}
