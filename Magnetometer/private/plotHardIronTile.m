function plotHardIronTile(cal,timelimits,labels)
%PLOTHARDIRONTILE Plot the hard-iron center of each calibration window against time.
%
%   plotHardIronTile(cal,timelimits,labels)
%
%   cal         calibration from fitMagCalibration2D or fitMagCalibration3D.
%   timelimits  x limits (datenum).
%   labels      legend label of each hard-iron component, e.g. ["c_X" "c_Y"].
%
%   Restart the colour order in each segment so a component keeps its colour across breaks, and
%   mark the breaks with dotted lines.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version, from plotMagCalibration2D/3D

hold on
for iseg = unique(cal.segment)'
    in = cal.segment == iseg;
    set(gca,'ColorOrderIndex',1)
    plot(cal.time(in),cal.hardiron(in,:),'.-','MarkerSize',8)
end
grid on
setDateAxis(timelimits)
legend(labels,'Location','best','AutoUpdate','off')
for b = cal.breaks'
    xline(b,'k:')
end
title('hard-iron center per window; breaks (:)')
end
