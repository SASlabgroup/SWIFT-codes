function plotByLobe(time,value,lobeA)
%PLOTBYLOBE Plot a per-record value against time, coloured by watch-circle lobe.
%
%   plotByLobe(time,value,lobeA)
%
%   time   record times (datenum).
%   value  value per record.
%   lobeA  true for records in lobe A (blue), false for lobe B (orange); see watchValidation.
%
%   Leave hold on.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version, from plotMagCalibration2D/3D

plot(time(lobeA),value(lobeA),'.','Color',[0 0.45 0.74],'MarkerSize',5)
hold on
plot(time(~lobeA),value(~lobeA),'.','Color',[0.85 0.33 0.1],'MarkerSize',5)
end
