function [hardiron,softiron] = magCalibrationAt(cal,time)
%MAGCALIBRATIONAT Return the hard and soft iron of a magnetometer calibration at one time.
%
%   [hardiron,softiron] = magCalibrationAt(cal,time)
%
%   cal       calibration from fitMagCalibration2D (levelled frame) or fitMagCalibration3D
%             (sensor body frame); the corrected field is softiron*(field - hardiron) in that
%             frame.
%   time      one time (datenum).
%   hardiron  hard iron (1 x 2 or 1 x 3), interpolated linearly in time and held constant
%             beyond the first and last window.
%   softiron  soft iron (2 x 2 or 3 x 3) of the nearest window.
%
%   Use only the windows on the same side of cal.breaks as time; return NaN if that side has
%   none.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

segment = discretize(time,[-Inf; cal.breaks; Inf]);
in = find(cal.segment == segment);
ndim = size(cal.hardiron,2);
hardiron = NaN(1,ndim);
softiron = NaN(ndim);
if isempty(in); return; end
t = min(max(time,cal.time(in(1))),cal.time(in(end)));   % clamp to the segment's windows
if isscalar(in)
    hardiron = cal.hardiron(in,:);
else
    hardiron = interp1(cal.time(in),cal.hardiron(in,:),t);
end
[~,nearest] = min(abs(cal.time(in)-t));
softiron = cal.softiron(:,:,in(nearest));
end
