cask "kalends" do
  version "@VERSION@"
  sha256 "@SHA@"

  url "https://github.com/@REPO@/releases/download/v#{version}/Kalends.dmg"
  name "Kalends"
  desc "Menu bar calendar with world clocks, weather and typed events"
  homepage "https://trykalends.vercel.app/"

  auto_updates true
  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "Kalends.app"

  uninstall quit: "com.cesar.Kalends"

  zap trash: [
    "~/Library/Application Scripts/com.cesar.Kalends",
    "~/Library/Containers/com.cesar.Kalends",
  ]
end
