type BrandLogoProps = {
  className?: string;
  compact?: boolean;
};

export default function BrandLogo({ className = "", compact = false }: BrandLogoProps) {
  return (
    <img
      className={`brand-logo${compact ? " brand-logo-compact" : ""}${className ? ` ${className}` : ""}`}
      src="/brand/pantrypilot-logo.png"
      alt="PantryPilot"
    />
  );
}
