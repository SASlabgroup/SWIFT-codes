function plotHeadingTile(records,heading,watchtime,watch,options,timelimits)
%PLOTHEADINGTILE Plot the calibrated and reported record-mean headings with the watch bearing.
%
%   plotHeadingTile(records,heading,watchtime,watch,options,timelimits)
%
%   records     magnetometer records (time, yaw: the heading the sensor reports, deg).
%   heading     calibrated record-mean heading, deg.
%   watchtime   times of the drag-corrected watch-circle bearing (watchValidation).
%   watch       watch-circle bearing, deg.
%   options     plot options with Sensor and Reference (see plotMagCalibration2D).
%   timelimits  x limits (datenum).
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version, from plotMagCalibration2D/3D

plot(watchtime,mod(watch,360),'k.','MarkerSize',4,'DisplayName','watch bearing (drag-corrected)')
hold on
plot(records.time,mod(records.yaw,360),'r.','MarkerSize',5, ...
    'DisplayName',options.Sensor + " " + options.Reference)
plot(records.time,mod(heading,360),'.','Color',[0 0.6 0.2],'MarkerSize',5, ...
    'DisplayName','calibrated magnetometer')
ylim([0 360]); yticks(0:90:360); grid on; ylabel('deg')
setDateAxis(timelimits)
legend('Location','eastoutside')
title("record-mean heading of the " + options.Sensor + " x axis")
end
