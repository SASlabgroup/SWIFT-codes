function [time,bearing,anchor,axisbearing,dwells] = watchBearingDrag(SWIFT,options)
%WATCHBEARINGDRAG Estimate the anchor-to-buoy bearing of a moored SWIFT across anchor drags.
%
%   [time,bearing,anchor,axisbearing,dwells] = watchBearingDrag(SWIFT,Name=Value)
%
%   SWIFT        SWIFT struct array with time (datenum), lat and lon (deg).
%   time         time of each fix with a bearing (datenum); with At, the requested times.
%   bearing      anchor-to-buoy bearing at those times (deg clockwise from north, 0-360); with At,
%                the bearing of the nearest fix, NaN where that fix is more than MaxGap away
%                (e.g. during a drag).
%   anchor       per accepted interval: time (median fix time), start, stop,
%                p_anchor_rt_origin_in_enu (n x 2: east, north) and radius; and origin_latlon,
%                the origin [lat lon] (deg).
%   axisbearing  bearing of the lobe axis (deg, 0-180), NaN with fewer than two fixes.
%   dwells       per dwell: start, stop, p_dwell_rt_origin_in_enu (n x 2) and circle (row of
%                anchor holding it, 0 if unused).
%
%   Method:
%     - dwells: runs of fixes that stay within DwellRadius of their median for at least
%       MinDwell, i.e. where the buoy held in a lobe of its watch circle. Merge consecutive
%       dwells whose medians are within MergeDistance;
%     - intervals: start a new interval at a dwell that misses the circle fitted to the dwells
%       of the current interval by more than StepDistance (an anchor drag). Drop intervals with
%       fewer than two dwells;
%     - circles: fit each interval with fitCircleKasa after dropping fixes more than
%       MaxDistance from its median. The mooring line sets the radius, so drop intervals whose
%       radius is outside 0.75-4/3 of the median radius as badly fit;
%     - bearings: atan2 of each interval's fixes (within MaxDistance of its anchor) about its
%       anchor. The lobe axis is the principal axis of these anchor-relative positions.
%
%   Positions are named p_<point>_rt_<reference>_in_<frame>, in metres. The origin is the median
%   position of the valid fixes (anchor.origin_latlon) and enu its local east/north frame, in a
%   flat-earth approximation.
%
%   Options (defaults): DwellRadius (15 m), MinDwell (1 h), MergeDistance (20 m), StepDistance
%   (8 m), MaxDistance (200 m), At ([]), MaxGap (30 min). Times are in days.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

arguments
    SWIFT struct
    options.DwellRadius (1,1) double = 15
    options.MinDwell (1,1) double = 1/24
    options.MergeDistance (1,1) double = 20
    options.StepDistance (1,1) double = 8
    options.MaxDistance (1,1) double = 200
    options.At double = []
    options.MaxGap (1,1) double = 1/48
end

% Keep the finite fixes, in time order
t = [SWIFT.time]';
lat = [SWIFT.lat]';
lon = [SWIFT.lon]';
valid = isfinite(t) & isfinite(lat) & isfinite(lon);
[t,order] = sort(t(valid));
lat = lat(valid);
lon = lon(valid);
lat = lat(order);
lon = lon(order);

% Initialize the outputs so that empty or unusable records return consistently
anchor = struct('time',[],'start',[],'stop',[],'p_anchor_rt_origin_in_enu',zeros(0,2), ...
    'radius',[],'origin_latlon',[NaN NaN]);
dwells = struct('start',[],'stop',[],'p_dwell_rt_origin_in_enu',zeros(0,2),'circle',[]);
time = zeros(0,1);
bearing = zeros(0,1);
axisbearing = NaN;
if isempty(t)
    if ~isempty(options.At)
        time = options.At(:);
        bearing = NaN(size(time));
    end
    return
end

% Project the fixes onto a local east/north plane about their median (metres per degree)
lat0 = median(lat);
lon0 = median(lon);
anchor.origin_latlon = [lat0 lon0];
p_buoy_rt_origin_in_enu = [(lon-lon0).*cosd(lat0)*111320 (lat-lat0)*110540];

% Find the dwells, merge interruptions, and split into intervals at anchor drags
dwells = findDwells(t,p_buoy_rt_origin_in_enu,options.DwellRadius,options.MinDwell);
dwells = mergeDwells(dwells,t,p_buoy_rt_origin_in_enu,options.MergeDistance);
dwells.circle = splitAtDrags(dwells,t,p_buoy_rt_origin_in_enu,options.StepDistance, ...
    options.MaxDistance);

% Fit a circle to each interval, then drop the intervals whose radius is off the typical one
intervals = setdiff(unique(dwells.circle)',0);
model = NaN(numel(intervals),3);
for k = 1:numel(intervals)
    [start,stop] = intervalSpan(dwells,intervals(k));
    in = t >= start & t <= stop;
    model(k,:) = watchCircle(p_buoy_rt_origin_in_enu(in,:),options.MaxDistance);
end
ratio = model(:,3)/median(model(:,3),'omitnan');
good = ratio >= 0.75 & ratio <= 4/3;
dwells.circle(ismember(dwells.circle,intervals(~good))) = 0;

% Compute the bearing of each kept fix about its interval's anchor
p_kept_rt_anchor_in_enu = zeros(0,2);
for k = find(good)'
    [start,stop] = intervalSpan(dwells,intervals(k));
    p_anchor_rt_origin_in_enu = model(k,1:2);
    p_buoy_rt_anchor_in_enu = p_buoy_rt_origin_in_enu - p_anchor_rt_origin_in_enu;
    fixes = t >= start & t <= stop & ...
        hypot(p_buoy_rt_anchor_in_enu(:,1),p_buoy_rt_anchor_in_enu(:,2)) <= options.MaxDistance;
    anchor.time(end+1,1) = median(t(fixes));
    anchor.start(end+1,1) = start;
    anchor.stop(end+1,1) = stop;
    anchor.p_anchor_rt_origin_in_enu(end+1,:) = p_anchor_rt_origin_in_enu;
    anchor.radius(end+1,1) = model(k,3);
    time = [time; t(fixes)];
    bearing = [bearing; compassBearing(p_buoy_rt_anchor_in_enu(fixes,:))];
    p_kept_rt_anchor_in_enu = [p_kept_rt_anchor_in_enu; p_buoy_rt_anchor_in_enu(fixes,:)];
end
% Renumber the dwells' intervals as rows of anchor
[~,dwells.circle] = ismember(dwells.circle,intervals(good));

% Take the lobe axis as the principal axis of the anchor-relative positions
if size(p_kept_rt_anchor_in_enu,1) >= 2
    [~,~,V] = svd(p_kept_rt_anchor_in_enu - mean(p_kept_rt_anchor_in_enu,1),0);
    axisbearing = mod(atan2d(V(1,1),V(2,1)),180);
end
if ~isempty(options.At)
    [time,bearing] = bearingAt(time,bearing,options.At(:),options.MaxGap);
end
end

function [start,stop] = intervalSpan(dwells,interval)
% Return the start of the interval's first dwell and the stop of its last.
member = find(dwells.circle == interval);
start = dwells.start(member(1));
stop = dwells.stop(member(end));
end

function bearing = compassBearing(p_in_enu)
% Return the bearing of each east/north position, deg clockwise from north (0-360).
bearing = mod(atan2d(p_in_enu(:,1),p_in_enu(:,2)),360);
end

function d = separation(p,q)
% Return the distance between two east/north positions.
d = hypot(p(1)-q(1),p(2)-q(2));
end

function [newtime,bearing] = bearingAt(time,bearing,newtime,maxgap)
% Sample the bearing of the nearest fix at newtime; return NaN where that fix is more than
% maxgap away.
sampled = NaN(size(newtime));
if isempty(time); bearing = sampled; return; end
[time,keep] = unique(time,'stable');
bearing = bearing(keep);
if isscalar(time)
    nearest = ones(size(newtime));
else
    % Interpolate the fix index with 'nearest' to find the closest fix to each newtime
    nearest = interp1(time,(1:numel(time))',newtime,'nearest','extrap');
end
sampled = bearing(nearest);
sampled(abs(time(nearest)-newtime) > maxgap) = NaN;
bearing = sampled;
end

function dwells = findDwells(t,p_buoy_rt_origin_in_enu,radius,minduration)
% Return the runs of consecutive fixes that stay within radius of the run's median position
% for at least minduration.
dwells = struct('start',[],'stop',[],'p_dwell_rt_origin_in_enu',zeros(0,2));
n = numel(t);
first = 1;
for k = 2:n+1
    % Extend the run while the next fix stays near the run's median
    if k <= n && separation(p_buoy_rt_origin_in_enu(k,:), ...
            median(p_buoy_rt_origin_in_enu(first:k-1,:),1)) <= radius
        continue
    end
    % Close the run first:k-1, keep it if it lasted long enough, and start the next one at k
    last = k-1;
    if t(last)-t(first) >= minduration
        dwells.start(end+1,1) = t(first);
        dwells.stop(end+1,1) = t(last);
        dwells.p_dwell_rt_origin_in_enu(end+1,:) = median(p_buoy_rt_origin_in_enu(first:last,:),1);
    end
    first = k;
end
end

function dwells = mergeDwells(dwells,t,p_buoy_rt_origin_in_enu,distance)
% Merge each dwell into the previous one when their medians are within distance, and
% recompute the merged median from its fixes.
k = 2;
while k <= numel(dwells.start)
    if separation(dwells.p_dwell_rt_origin_in_enu(k,:),dwells.p_dwell_rt_origin_in_enu(k-1,:)) > distance
        k = k+1;
        continue
    end
    dwells.stop(k-1) = dwells.stop(k);
    in = t >= dwells.start(k-1) & t <= dwells.stop(k-1);
    dwells.p_dwell_rt_origin_in_enu(k-1,:) = median(p_buoy_rt_origin_in_enu(in,:),1);
    for field = ["start","stop","p_dwell_rt_origin_in_enu"]
        dwells.(field)(k,:) = [];
    end
end
end

function circle = splitAtDrags(dwells,t,p_buoy_rt_origin_in_enu,stepdistance,maxdistance)
% Number the dwells' intervals: start a new interval at a dwell that misses the circle fitted
% to the current interval's dwells by more than stepdistance. Set intervals with fewer than
% two dwells to 0.
n = numel(dwells.start);
circle = zeros(n,1);
if n < 2; return; end
circle(:) = 1;   % the first two dwells always belong to interval 1
first = 1;      % first dwell of the current interval
current = 1;     % number of the current interval
for k = 3:n
    % Test dwell k once the current interval has at least two dwells to fit
    if k-first >= 2
        in = t >= dwells.start(first) & t <= dwells.stop(k-1);
        model = watchCircle(p_buoy_rt_origin_in_enu(in,:),maxdistance);
        residual = abs(separation(dwells.p_dwell_rt_origin_in_enu(k,:),model(1:2)) - model(3));
        if isfinite(residual) && residual > stepdistance
            current = current+1;
            first = k;
        end
    end
    circle(k) = current;
end
for c = unique(circle)'
    if sum(circle == c) < 2
        circle(circle == c) = 0;
    end
end
end

function model = watchCircle(position,maxdistance)
% Fit a circle (fitCircleKasa) after dropping positions more than maxdistance from the median,
% since the algebraic fit is not robust to gross outliers.
origin = median(position,1);
position(vecnorm(position-origin,2,2) > maxdistance,:) = [];
model = fitCircleKasa(position(:,1),position(:,2));
end
