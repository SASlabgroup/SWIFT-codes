function cal = fitMagCalibration2D(time,mh_in_level,window,step,breaks)
%FITMAGCALIBRATION2D Fit a windowed hard- and soft-iron calibration to a levelled magnetometer.
%
%   cal = fitMagCalibration2D(time,mh_in_level,window,step,breaks)
%
%   time         time of each record (datenum).
%   mh_in_level  cell array, per record, of the horizontal field in the levelled frame, [X Y]
%                (n x 2: the first two columns of levelMagField).
%   window       fit window length, days (e.g. 24.84 h: two M2 cycles).
%   step         spacing of the window centers, days.
%   breaks       times at which the magnetic environment changes (e.g. battery changes); no
%                window spans one. Optional.
%
%   cal          method, breaks, and per window: time (center), hardiron (1 x 2), softiron
%                (2 x 2) and segment (between breaks).
%
%   The corrected field at time t is S*(mh_in_level - c_in_level), with
%   [c_in_level,S] = magCalibrationAt(cal,t): c_in_level is the hard iron, and S (symmetric,
%   unit determinant) the soft iron. S stretches the ellipse into a circle without rotating it,
%   so it cannot absorb a mounting offset.
%
%   Method, per window (RANSAC):
%     - candidate: the conic through 5 random samples, kept only if it is an ellipse with
%       semi-axes within 0.5-1.5 of the field radius;
%     - score: the number of 10-deg heading bins (about its center) that its inliers occupy,
%       ties broken by inlier count. A moored buoy spends most of its time in the two
%       watch-circle lobes, which need not be 180 deg apart, so a mean, a circle through the two
%       clusters, or inlier count alone all bias the center; the bin score rewards ellipses that
%       also pass through the sparse slack-water turning arcs;
%     - refit: direct ellipse fit to the winner's inliers, every heading bin weighted equally.
%   Drop windows with fewer than 100 samples or whose inliers cover fewer than a third of the
%   bins. A segment shorter than 24 h has too few turns to fit an ellipse: give it one center,
%   the mean of the record-mean field, and no shape correction. cal.method is "ransac2d", or
%   "mean" if any segment was fit that way.
%
%   Levelling first means a large body-frame hard iron, which projects differently as the tilt
%   changes, is not removed; see fitMagCalibration3D.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

if nargin < 5; breaks = []; end
nbin = 36;          % 10-deg heading bins
niter = 1000;       % RANSAC candidates per window
inliertol = 0.1;    % inlier distance, fraction of the field radius
stream = RandStream('mt19937ar','Seed',1);   % reproducible RANSAC

time = time(:);
breaks = sort(breaks(:));
segment = discretize(time,[-Inf; breaks; Inf]);
% Mean field of each record (cellfun applies the mean to every cell)
recordmean = cell2mat(cellfun(@(p) mean(p,1),mh_in_level(:),'UniformOutput',false));

cal.method = "ransac2d";
cal.breaks = breaks;
cal.time = zeros(0,1);
cal.hardiron = zeros(0,2);
cal.softiron = zeros(2,2,0);
cal.segment = zeros(0,1);
for iseg = unique(segment)'
    in = find(segment == iseg);
    if max(time(in))-min(time(in)) < 1
        % Too short for an ellipse: one center, no shape correction
        cal.method = "mean";
        cal = addWindow(cal,mean(time(in)),mean(recordmean(in,:),1,'omitnan'),eye(2),iseg);
        continue
    end
    % Estimate the field radius about a running mean; it only sets the inlier band and the
    % plausible ellipse size
    centered = cell(numel(in),1);
    for j = 1:numel(in)
        near = in(abs(time(in)-time(in(j))) <= window/2);
        centered{j} = mh_in_level{in(j)} - mean(recordmean(near,:),1,'omitnan');
    end
    centered = vertcat(centered{:});
    radius0 = median(hypot(centered(:,1),centered(:,2)));

    for t = min(time(in)):step:max(time(in))
        samples = vertcat(mh_in_level{in(abs(time(in)-t) <= window/2)});
        if size(samples,1) < 100; continue; end
        [c_in_level,S,nbins] = ransacEllipse(samples,radius0,inliertol*radius0,nbin,niter,stream);
        if nbins < nbin/3; continue; end   % too few heading bins to constrain an ellipse
        cal = addWindow(cal,t,c_in_level,S/sqrt(det(S)),iseg);
    end
end
end

function cal = addWindow(cal,t,c_in_level,S,iseg)
% Append one window's fit to cal.
cal.time(end+1,1) = t;
cal.hardiron(end+1,:) = c_in_level;
cal.softiron(:,:,end+1) = S;
cal.segment(end+1,1) = iseg;
end

function [center,S,nbins] = ransacEllipse(xy,radius0,tol,nbin,niter,stream)
% Return the center and shape S (Q = S^2) of the RANSAC ellipse and the heading bins its
% inliers cover. Keep the candidate whose inliers (Sampson distance < tol) cover the most
% bins, ties broken by inlier count, then refit its inliers.
n = size(xy,1);
best = [-Inf -Inf];
center = [NaN NaN];
S = NaN(2);
keep = false(n,1);
for iter = 1:niter
    % The conic through 5 points is the null space of their design matrix
    conic = null(conicDesign(xy(randperm(stream,n,5),:)));
    if size(conic,2) ~= 1; continue; end   % degenerate sample: no unique conic
    [c,Q] = ellipseGeometry(conic);
    if ~isPlausibleEllipse(Q,radius0); continue; end
    inlier = sampsonDistance(conic,xy) < tol;
    score = [binsCovered(xy(inlier,:)-c,nbin) sum(inlier)];
    if isBetter(score,best)
        best = score;
        center = c;
        S = sqrtm(Q);
        keep = inlier;
    end
end
nbins = best(1);
if ~isfinite(center(1)); return; end
[c,Q] = ellipseGeometry(fitEllipse(xy(keep,:),center,nbin));
if isPlausibleEllipse(Q,radius0)
    center = c;
    S = sqrtm(Q);
end
end

function tf = isBetter(score,best)
% Return true if score covers more heading bins than best, or as many with more inliers.
tf = score(1) > best(1) || (score(1) == best(1) && score(2) > best(2));
end

function D = conicDesign(xy)
% Return rows [x^2 xy y^2 x y 1] of the conic A x^2 + B xy + C y^2 + D x + E y + F = 0.
D = [xy(:,1).^2 xy(:,1).*xy(:,2) xy(:,2).^2 xy(:,1) xy(:,2) ones(size(xy,1),1)];
end

function [center,Q] = ellipseGeometry(conic)
% Return the center and quadratic form Q of the conic, (x - center)' Q (x - center) = 1. Q is
% not positive definite if the conic is not an ellipse.
A = conic(1); B = conic(2); C = conic(3); D = conic(4); E = conic(5); F = conic(6);
center = (-([2*A B; B 2*C]\[D; E]))';
F0 = F + (D*center(1) + E*center(2))/2;
Q = -[A B/2; B/2 C]/F0;
end

function tf = isPlausibleEllipse(Q,radius0)
% Return true if Q is a real ellipse with both semi-axes within 0.5-1.5 radius0.
e = eig(Q);
semiaxes = 1./sqrt(e);
tf = isreal(e) && all(e > 0) && all(semiaxes > 0.5*radius0) && all(semiaxes < 1.5*radius0);
end

function d = sampsonDistance(conic,xy)
% Return the first-order geometric distance of each sample to the conic.
value = conicDesign(xy)*conic(:);
gx = 2*conic(1)*xy(:,1) + conic(2)*xy(:,2) + conic(4);
gy = conic(2)*xy(:,1) + 2*conic(3)*xy(:,2) + conic(5);
d = abs(value)./hypot(gx,gy);
end

function n = binsCovered(d,nbin)
% Return the number of heading bins holding at least 3 samples (d relative to the center).
if isempty(d); n = 0; return; end
bin = discretize(atan2d(d(:,2),d(:,1)),linspace(-180,180,nbin+1));
n = sum(accumarray(bin,1,[nbin 1]) >= 3);
end

function conic = fitEllipse(xy,center,nbin)
% Fit an ellipse by direct least squares (Fitzgibbon et al. 1999, in the numerically stable
% form of Halir & Flusser 1998), weighting each sample by 1/(samples in its heading bin about
% center) so every bin counts equally.
bin = discretize(atan2d(xy(:,2)-center(2),xy(:,1)-center(1)),linspace(-180,180,nbin+1));
count = accumarray(bin,1,[nbin 1]);
w = 1./count(bin);
D1 = [xy(:,1).^2 xy(:,1).*xy(:,2) xy(:,2).^2];   % quadratic part
D2 = [xy(:,1) xy(:,2) ones(size(xy,1),1)];       % linear part
S1 = D1'*(w.*D1);
S2 = D1'*(w.*D2);
S3 = D2'*(w.*D2);
T = -(S3\S2');                                   % linear coefficients given the quadratic ones
M = S1 + S2*T;
M = [M(3,:)/2; -M(2,:); M(1,:)/2];               % premultiply by inv(C1), 4ac - b^2 = 1
[V,~] = eig(M);
isellipse = 4*V(1,:).*V(3,:) - V(2,:).^2 > 0;
a1 = V(:,find(isellipse,1));
conic = [a1; T*a1];
end
