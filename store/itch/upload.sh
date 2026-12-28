# Sends build/apps to itch.io with itch.io's own tool. upload.sh runs this. The first time itch.io opens in the browser and asks who you are; a workflow shows
# the key in BUTLER_API_KEY instead (notes/releases.md).
V=15.32.0
case "$(uname -sm)" in # a new version of the tool needs new sums: shasum -a 256
	"Darwin arm64") on=darwin-arm64 SUM=f1c460f08c02686b49f8da74344e5578ece9ea1a8bae1779445b5d98e0a794b3 ;;
	"Linux aarch64") on=linux-arm64 SUM=4f2da37785fd9cbc15052427490e4e4f5cd735a019f21554d6273fa9a3490152 ;;
	"Linux x86_64") on=linux-amd64 SUM=2335971394ef6596f95ded0833e85ee28755e13761716ef4c91d6b11f69162f5 ;;
esac
butler=build/butler/$V-$on/butler
if [ ! -x $butler ]; then
	mkdir -p build/butler/$V-$on
	curl -fsSL -o build/butler/$V.zip https://broth.itch.zone/butler/$on/$V/archive/default
	echo "$SUM  build/butler/$V.zip" | shasum -a 256 -c -
	unzip -qo build/butler/$V.zip -d build/butler/$V-$on
	rm build/butler/$V.zip
fi
for one in mac windows linux; do # the name says which platform the file is for
	$butler push build/apps/$one emerconn/gravescraper:$one --userversion "$version" $DRY
done
