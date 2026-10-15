function plotWatchResidual(time,heading,recordwatch,lobeA,timelimits)
%PLOTWATCHRESIDUAL Plot the calibrated heading minus the watch-circle bearing by lobe.
%
%   plotWatchResidual(time,heading,recordwatch,lobeA,timelimits)
%
%   time         record times (datenum).
%   heading      calibrated record-mean heading, deg.
%   recordwatch  watch-circle bearing at each record, deg (watchValidation).
%   lobeA        true for records in lobe A (watchValidation).
%   timelimits   x limits (datenum).
%
%   If the sensor x axis is mounted at a fixed angle to the buoy's line to its anchor, the
%   residual is constant. Mark the mean residual and the nearest multiple of 90 deg (the
%   nominal mount), and report the difference.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

% Wrap the residual to [-180, 180)
residual = mod(heading-recordwatch+180,360)-180;
if ~any(isfinite(residual))
    title('heading minus watch bearing: no SWIFT position file')
    return
end
offset = meandir(residual(isfinite(residual)));
mount90 = 90*round(offset/90);
plotByLobe(time,residual,lobeA)
yline(mount90,'k-'); yline(offset,'k--')
ylim([-180 180]); yticks(-180:90:180); grid on; ylabel('deg')
setDateAxis(timelimits)
legend('lobe A','lobe B',sprintf('nearest 90: %d%c',mount90,char(176)), ...
    sprintf('mean %.1f%c',offset,char(176)),'Location','eastoutside')
title(sprintf('heading minus watch bearing; residual to %d%c = %.1f%c', ...
    mount90,char(176),offset-mount90,char(176)))
end
