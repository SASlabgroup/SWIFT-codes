function model = fitCircleKasa(x,y)
%FITCIRCLEKASA Fit a circle to points by algebraic (Kasa) least squares.
%
%   model = fitCircleKasa(x,y)
%
%   x, y   point coordinates (vectors of the same length); nonfinite pairs are ignored.
%   model  [xCenter yCenter radius], or [NaN NaN NaN] if fewer than three points remain, the
%          points are collinear, or the fit has no real radius.
%
%   Solve x^2 + y^2 + D*x + E*y + F = 0 for D, E, F in the least-squares sense. The fit is not
%   robust: remove gross outliers first.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version, moved out of fitSWIFTmooring

x = x(:);
y = y(:);
valid = isfinite(x) & isfinite(y);
x = x(valid);
y = y(valid);
model = [NaN NaN NaN];
if numel(x) < 3; return; end

% Center the coordinates on their mean so the solve is well conditioned
origin = [mean(x) mean(y)];
xy = [x-origin(1) y-origin(2)];
A = [xy ones(numel(x),1)];
if rank(A) < 3; return; end   % collinear points
coef = A \ -sum(xy.^2,2);
center = -coef(1:2)'/2;
radiusSquared = sum(center.^2) - coef(3);
if radiusSquared <= 0; return; end
model = [origin+center sqrt(radiusSquared)];
end
