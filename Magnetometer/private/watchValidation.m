function [watchtime,watch,recordwatch,lobeA] = watchValidation(folder,swiftfile,time)
%WATCHVALIDATION Return the drag-corrected watch-circle bearing and each record's lobe.
%
%   [watchtime,watch,recordwatch,lobeA] = watchValidation(folder,swiftfile,time)
%
%   folder       mission folder, searched for *_L4.mat if swiftfile is "".
%   swiftfile    SWIFT .mat file with lat/lon, or "".
%   time         record times (datenum).
%   watchtime    times of the fixes with a bearing (watchBearingDrag).
%   watch        anchor-to-buoy bearing at those fixes, deg.
%   recordwatch  bearing at each record time (nearest fix), deg.
%   lobeA        true for records on the lobe-A side of the lobe axis.
%
%   Use the bearing for validation only. Without a SWIFT file, return NaN bearings and count
%   all records as lobe A.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

watchtime = NaN;
watch = NaN;
recordwatch = NaN(size(time));
lobeA = true(size(time));
if swiftfile == ""
    l4 = dir(fullfile(folder,'*_L4.mat'));
    if isempty(l4); return; end
    swiftfile = fullfile(l4(1).folder,l4(1).name);
end
loaded = load(swiftfile,'SWIFT');
[watchtime,watch,~,axisbearing] = watchBearingDrag(loaded.SWIFT);
[~,recordwatch] = watchBearingDrag(loaded.SWIFT,At=time);
lobeA = cosd(recordwatch-axisbearing) > 0;
end
