# Sends build/apps to itch.io with itch.io's own tool. upload.sh runs this. The first time itch.io opens in the browser and asks who you are.
V=15.32.0 SUM=f1c460f08c02686b49f8da74344e5578ece9ea1a8bae1779445b5d98e0a794b3 # a new version of the tool needs a new sum: shasum -a 256
butler=build/butler/$V/butler
if [ ! -x $butler ]; then
	mkdir -p build/butler/$V
	curl -fsSL -o build/butler/$V.zip https://broth.itch.zone/butler/darwin-arm64/$V/archive/default
	echo "$SUM  build/butler/$V.zip" | shasum -a 256 -c -
	unzip -qo build/butler/$V.zip -d build/butler/$V
	rm build/butler/$V.zip
fi
for one in mac windows linux; do # the name says which platform the file is for
	$butler push build/apps/$one emerconn/gravescraper:$one --userversion "$version" $DRY
done
