function setDateAxis(timelimits)
%SETDATEAXIS Set the current x axis to timelimits (datenum) with daily mm/dd ticks.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version, from plotMagCalibration2D/3D

xlim(timelimits)
xticks(floor(timelimits(1)):ceil(timelimits(2)))
datetick('x','mm/dd','keeplimits','keepticks')
end
