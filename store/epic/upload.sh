# Sends the Windows and the Mac app to the Epic Games Store with Epic's own tool, BuildPatchTool. upload.sh runs this. Epic's store doesn't run on Linux.
# An upload is not public: the user makes the builds active in Epic's developer portal and publishes there (store/epic/settings.md). No tool can do that.
# The five values come from the portal as well. On GitHub all five are secrets.
V=1.8.8
SUM=9d56626cc073c1c5f12134a43e5d3be9e4c68146ecbe882f1645f0d3435b2660 # a new version of the tool needs a new sum: shasum -a 256
missing=
for key in EPIC_ORG_ID EPIC_PRODUCT_ID EPIC_ARTIFACT_DEV_ID EPIC_BPT_CLIENT_ID EPIC_BPT_CLIENT_SECRET; do
	eval "[ \"\$$key\" ]" || missing="$missing $key"
done
[ ! "$missing" ] || { echo "::error::Epic got no game. Missing keys:$missing (store/epic/settings.md says where the keys are)"; exit 1; }
case "$(uname -sm)" in
	Darwin*) on=Mac ;;
	"Linux x86_64") on=Linux ;;
	*) echo "::error::Epic's tool doesn't run on $(uname -sm)"; exit 1 ;;
esac
home=$PWD/build/epic
tool=$home/$V/Engine/Binaries/$on/BuildPatchTool
if [ ! -x "$tool" ]; then
	mkdir -p "$home"
	curl -fsSL -o "$home/$V.zip" "https://download.epicgames.com/Builds/BuildPatchTool/Installers/BuildPatchTool_$V.zip"
	echo "$SUM  $home/$V.zip" | shasum -a 256 -c -
	unzip -qo "$home/$V.zip" -x '*.exe' -d "$home/$V"
	chmod +x "$tool"
	rm "$home/$V.zip"
fi
export EPIC_BPT_CLIENT_SECRET # the tool takes the secret from there, so no log ever shows the secret
epic() {
	"$tool" -OrganizationId="$EPIC_ORG_ID" -ProductId="$EPIC_PRODUCT_ID" -ArtifactId="$EPIC_ARTIFACT_DEV_ID" -ClientId="$EPIC_BPT_CLIENT_ID" -ClientSecretEnvVar=EPIC_BPT_CLIENT_SECRET "$@"
}
epic -mode=ListBinaries -OutputFile="$home/there.json"
for one in windows mac; do
	case $one in windows) app=Gravescraper.exe ;; mac) app=Gravescraper.app/Contents/MacOS/Gravescraper ;; esac
	[ -f "build/apps/$one/$app" ] || { echo "::error::build/apps/$one/$app is not there"; exit 1; }
	name=$version-$one # Epic wants another version for each system
	if grep -qF "\"$name\"" "$home/there.json"; then
		echo "Epic has $name already" # after a run that broke off in the middle
	elif [ "$DRY" ]; then
		echo "Would send $name to Epic: $(du -sh "build/apps/$one" | cut -f 1), starts with $app"
	else
		epic -mode=UploadBinary -BuildRoot="$PWD/build/apps/$one" -CloudDir="$home/cloud" -BuildVersion="$name" -AppLaunch="$app" -AppArgs=""
	fi
done
