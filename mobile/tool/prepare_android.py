from pathlib import Path

manifest = Path(__file__).resolve().parents[1] / "android/app/src/main/AndroidManifest.xml"
text = manifest.read_text()

if "android.permission.INTERNET" not in text:
    text = text.replace(
        "<manifest xmlns:android=\"http://schemas.android.com/apk/res/android\">",
        "<manifest xmlns:android=\"http://schemas.android.com/apk/res/android\">\n    <uses-permission android:name=\"android.permission.INTERNET\" />",
        1,
    )

if "android:usesCleartextTraffic" not in text:
    text = text.replace(
        "<application\n",
        '<application\n        android:usesCleartextTraffic="true"\n',
        1,
    )

text = text.replace('android:label="event_planner"', 'android:label="Gather"')
manifest.write_text(text)
