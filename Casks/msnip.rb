cask "msnip" do
  arch arm: "arm64", intel: "x86_64"

  version "1.0.8"
  sha256 arm:   "a053ed7c8d49fab5aab5d05dd34ebe40a88f4610191f69b3df9b060a7d44b272",
         intel: "2453b75e56f55f353fa26f4b6725e9db3e97aa48c18d0e287efe917ec64d28cc"

  url "https://github.com/xy-tuoren/MSnip/releases/download/v#{version}/MSnip-v#{version}-macOS-#{arch}.zip"
  name "MSnip"
  name "麦截"
  desc "Screenshot, annotation, pinning, recording, OCR and translation tool"
  homepage "https://github.com/xy-tuoren/MSnip"

  depends_on macos: :sonoma

  app "MSnip.app"

  postflight_steps do
    run "/usr/bin/xattr",
        args:           ["-dr", "com.apple.quarantine", "{{appdir}}/MSnip.app"],
        writable_paths: ["MSnip.app"],
        writable_base:  :appdir
  end

  zap trash: [
    "~/Library/Application Support/MSnip",
    "~/Library/Caches/top.xy.msnip",
    "~/Library/LaunchAgents/top.xy.msnip.launch.plist",
  ]
end
