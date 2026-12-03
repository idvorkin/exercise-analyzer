#!/bin/sh
# The app target's last build phase (story 089, ea-bsi): a build for a device without the pose model fails, whichever
# path made it (`just run-device`, `just ota`, BugKit's deploy-all, Xcode). The model is gitignored and the target
# takes whatever is in its folder, so without this such a build succeeds and the app can't find poses. A simulator
# build may go without it.
[ "${PLATFORM_NAME:-}" = iphoneos ] || exit 0
model="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/yolo26n-pose.mlmodelc"
[ -d "$SRCROOT/ExerciseAnalyzer/yolo26n-pose.mlpackage" ] && [ -s "$model/coremldata.bin" ] && exit 0
echo "error: the pose model is not in this build (no $model): run just model, then build again"
exit 1
