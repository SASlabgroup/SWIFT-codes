function cal = fitMagCalibration3D(time,m_in_body,level_in_body,window,step,breaks,inclination)
%FITMAGCALIBRATION3D Fit a windowed, inclination-constrained 3D magnetometer calibration.
%
%   cal = fitMagCalibration3D(time,m_in_body,level_in_body,window,step,breaks,inclination)
%
%   time           time of each record (datenum).
%   m_in_body      cell array, per record, of field samples in the sensor body frame (n x 3).
%   level_in_body  cell array, per record, of the unit vertical axis in the same frame (n x 3;
%                  see levelMagField).
%   window         fit window length, days (e.g. 24.84 h: two M2 cycles).
%   step           spacing of the window centers, days.
%   breaks         times at which the magnetic environment changes (e.g. battery changes); no
%                  window spans one. May be empty.
%   inclination    magnetic inclination along level_in_body, deg (positive down for a down
%                  vector), e.g. from WMM.
%
%   cal            method, inclination, breaks, and per window: time (center), hardiron
%                  (1 x 3), softiron (3 x 3) and segment (between breaks).
%
%   The corrected field at time t is m_cal_in_body = S*(m_in_body - c_in_body), with
%   [c_in_body,S] = magCalibrationAt(cal,t): c_in_body is the hard iron, and S (symmetric) the
%   soft iron and scale. The fit makes m_cal_in_body a unit vector at the Earth's inclination:
%   its component along level_in_body is sin(inclination) and its horizontal magnitude
%   cos(inclination). The hard iron is removed in the body frame, before levelling, so it
%   cannot leak into the horizontal field as the tilt changes (unlike fitMagCalibration2D).
%
%   Method, per window (RANSAC, in units normalized by the window's mean field and median
%   radius):
%     - candidate: Levenberg-Marquardt solve for c and S on 9 random samples, kept only if
%       plausible (isPlausible);
%     - score: the number of 10-deg heading bins that its inliers cover, ties broken by inlier
%       count. A moored buoy spends most of its time in the two watch-circle lobes, so inlier
%       count alone would favor fits through those two clusters;
%     - refit: on the winner's inliers, every heading bin weighted equally.
%   Constraining the vertical component pins the fit along the vertical, where a moored buoy's
%   small tilts give little coverage; an unconstrained ellipsoid wanders there. Leave windows
%   with fewer than 200 samples or no plausible fit to their neighbors. Fit a segment shorter
%   than 24 h as one window.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

time = time(:);
breaks = sort(breaks(:));
segment = discretize(time,[-Inf; breaks; Inf]);
stream = RandStream('mt19937ar','Seed',1);   % reproducible RANSAC

cal.method = "ransac3d";
cal.inclination = inclination;
cal.breaks = breaks;
cal.time = zeros(0,1);
cal.hardiron = zeros(0,3);
cal.softiron = zeros(3,3,0);
cal.segment = zeros(0,1);
for iseg = unique(segment)'
    in = find(segment == iseg);
    span = max(time(in))-min(time(in));
    if span < 1
        % Short segment: fit one window spanning all of it (plus 1 h)
        centers = mean(time(in));
        halfwidth = span/2 + 1/24;
    else
        centers = min(time(in)):step:max(time(in));
        halfwidth = window/2;
    end
    for t = centers
        inwindow = in(abs(time(in)-t) <= halfwidth);
        M = vertcat(m_in_body{inwindow});       % field samples, body frame
        D = vertcat(level_in_body{inwindow});   % vertical axis, same frame
        if size(M,1) < 200; continue; end
        [c,S] = ransacFit(M,D,inclination,stream);
        if ~isfinite(c(1)); continue; end
        cal.time(end+1,1) = t;
        cal.hardiron(end+1,:) = c;
        cal.softiron(:,:,end+1) = S;
        cal.segment(end+1,1) = iseg;
    end
end
end

function [c,S] = ransacFit(M,D,inclination,stream)
% Return the RANSAC hard iron c and soft iron S of one window, or NaN if no candidate is
% plausible. Fit in normalized units (field about its mean, unit median radius).
niter = 200;      % RANSAC candidates
tol = 0.1;        % inlier residual, normalized units
mu = mean(M,1);
scale = median(vecnorm(M-mu,2,2));
X = (M-mu)/scale;
x0 = [0 0 0 1 1 1 0 0 0]';          % center at the mean, S = identity
n = size(X,1);
best = [-Inf -Inf];
xbest = [];
keep = [];
for iter = 1:niter
    sample = randperm(stream,n,9);
    x = levenbergMarquardt(X(sample,:),D(sample,:),ones(9,1),x0,inclination,30);
    if isempty(x) || ~isPlausible(x); continue; end
    [rv,rh] = residuals(x,X,D,inclination);
    inlier = abs(rv) < tol & abs(rh) < tol;
    score = [binsCovered(corrected(x,X(inlier,:)),D(inlier,:)) sum(inlier)];
    if isBetter(score,best)
        best = score;
        xbest = x;
        keep = inlier;
    end
end
c = [NaN NaN NaN];
S = NaN(3);
if isempty(xbest) || sum(keep) < 50; return; end
% Refit the winner's inliers with every heading bin weighted equally
w = binWeights(corrected(xbest,X(keep,:)),D(keep,:));
x = levenbergMarquardt(X(keep,:),D(keep,:),w,xbest,inclination,50);
if isempty(x) || ~isPlausible(x); x = xbest; end
% Convert back to raw units: p = S*(m - c)
[cn,Sn] = unpack(x);
c = cn*scale + mu;
S = Sn/scale;
end

function tf = isPlausible(x)
% Return true if, in normalized units, the hard iron is within 3 of the window mean and the
% soft iron is positive definite with an axis ratio below 3 and a scale between 1/3 and 3.
[c,S] = unpack(x);
e = eig(S);
tf = norm(c) < 3 && all(e > 1/3) && all(e < 3) && max(e)/min(e) < 3;
end

function tf = isBetter(score,best)
% Return true if score covers more heading bins than best, or as many with more inliers.
tf = score(1) > best(1) || (score(1) == best(1) && score(2) > best(2));
end

function [c,S] = unpack(x)
% Split the parameter vector x = [c(3); diagonal of S(3); off-diagonals S12, S13, S23].
c = x(1:3)';
S = [x(4) x(7) x(8); x(7) x(5) x(9); x(8) x(9) x(6)];
end

function p = corrected(x,X)
% Return the corrected field S*(X - c), one row per sample.
[c,S] = unpack(x);
p = (X-c)*S';     % S is symmetric
end

function [rv,rh] = residuals(x,X,D,inclination)
% Return the misfit of the corrected field's vertical component and horizontal magnitude.
p = corrected(x,X);
v = sum(p.*D,2);
rv = v - sind(inclination);
rh = vecnorm(p - v.*D,2,2) - cosd(inclination);
end

function x = levenbergMarquardt(X,D,w,x,inclination,niter)
% Minimize the weighted sum of squares of both residuals from x, with a numerical Jacobian.
% Return empty if the residuals stop being finite.
sw = sqrt([w; w]);
r = sw.*stackedResiduals(x);
lambda = 1e-2;    % damping
h = 1e-6;         % finite-difference step
for iter = 1:niter
    J = zeros(numel(r),numel(x));
    for j = 1:numel(x)
        xj = x;
        xj(j) = xj(j) + h;
        J(:,j) = (sw.*stackedResiduals(xj) - r)/h;
    end
    A = J'*J;
    step = -(A + lambda*diag(diag(A)+1e-12))\(J'*r);
    xnew = x + step;
    rnew = sw.*stackedResiduals(xnew);
    if ~all(isfinite(rnew)); x = []; return; end
    if sum(rnew.^2) < sum(r.^2)
        % Accept the step and trust the quadratic model more
        x = xnew;
        r = rnew;
        lambda = lambda/3;
        if norm(step) < 1e-8; break; end
    else
        % Reject the step and damp more
        lambda = lambda*5;
    end
end
    function rr = stackedResiduals(xx)
        [rv,rh] = residuals(xx,X,D,inclination);
        rr = [rv; rh];
    end
end

function n = binsCovered(p,D)
% Return the number of heading bins holding at least 3 samples.
if isempty(p); n = 0; return; end
count = accumarray(headingBin(p,D),1,[36 1]);
n = sum(count >= 3);
end

function w = binWeights(p,D)
% Return 1/(samples in each sample's heading bin), so every bin counts equally.
bin = headingBin(p,D);
count = accumarray(bin,1,[36 1]);
w = 1./count(bin);
end

function bin = headingBin(p,D)
% Return the 10-deg bin (1-36) of the horizontal direction of each p (levelMagField).
m_in_level = levelMagField(p,D);
bin = discretize(atan2d(m_in_level(:,2),m_in_level(:,1)),linspace(-180,180,37));
end
