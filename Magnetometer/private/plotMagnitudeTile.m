function plotMagnitudeTile(time,magnitude,lobeA,timelimits,label)
%PLOTMAGNITUDETILE Plot the record-mean field magnitude / median by watch-circle lobe.
%
%   plotMagnitudeTile(time,magnitude,lobeA,timelimits,label)
%
%   time        record times (datenum).
%   magnitude   record-mean corrected field magnitude, normalized by its median.
%   lobeA       true for records in lobe A (watchValidation).
%   timelimits  x limits (datenum).
%   label       title text before the standard deviation, e.g. "field magnitude / median".
%
%   A correct calibration holds the magnitude at 1.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version, from plotMagCalibration2D/3D

plotByLobe(time,magnitude,lobeA)
yline(1,'k--')
ylim([0.7 1.3]); grid on
setDateAxis(timelimits)
title(sprintf('%s: sd %.1f%%',label,100*std(magnitude,'omitnan')))
end
