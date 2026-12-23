function test_clean_channels_parfor
% Compare serial and parallel channel rejection (#58). Closes any open pool.
disp(which('clean_channels'));
if isempty(which('eeglab'))
    error('Add EEGLAB to the path and run eeglab nogui before this test.');
end

rng('default');
a = rand(1,1000);
rng(5489,'twister');
assert(isequal(a, rand(1,1000)), 'Serial random stream changed.');

sample = fullfile(fileparts(which('eeglab')), 'sample_data', 'eeglab_data.set');
EEG = pop_loadset('filename', sample);
EEG = clean_drifts(EEG, [0.25 0.75]);
labels = {EEG.chanlocs.labels};
[~, standard] = clean_channels(EEG);
fprintf('Serial default: %s\n', strjoin(labels(standard)));
assert(isequal(labels(standard), {'EOG1','T8'}));

% Default settings can hide differences in the sampled channel subsets.
[~, serial] = clean_channels(EEG, 0.95, [], [], [], 10);
fprintf('Serial sensitive: %s\n', strjoin(labels(serial)));
assert(isequal(labels(serial), {'FPz','EOG1','EOG2','T7','T8','CP5','P7'}));

ran = {};
if ~isempty(which('backgroundPool'))
    f = parfeval(backgroundPool, @clean_channels, 2, EEG, 0.95, [], [], [], 10);
    [~, bg] = fetchOutputs(f);
    fprintf('Background: %s\n', strjoin(labels(bg)));
    assert(isequal(bg, serial), 'Background mask differs from the serial run.');
    ran{end+1} = 'Background';
else
    disp('SKIPPED Background: backgroundPool is unavailable.');
end

mismatches = 0;
bad_streams = {};
for kind = {'Threads', 'Processes'}
    % Start fresh because each worker caches its projection matrix.
    try
        delete(gcp('nocreate'));
        pool = parpool(kind{1}, 2);
    catch err
        fprintf('SKIPPED %s: %s\n', kind{1}, err.message);
        continue
    end
    cleanup = onCleanup(@() delete(pool));
    masks = false(EEG.nbchan, 4);
    parfor i = 1:4
        before = rng;
        [~, masks(:,i)] = clean_channels(EEG, 0.95, [], [], [], 10);
        restored(i) = isequal(rng, before);
    end
    % Later loops must still draw from each worker's own stream.
    parfor i = 1:4
        state = rng;
        types{i} = state.Type;
        draws(i) = rand;
    end
    clear cleanup
    fprintf('%s after cleaning: %s, draws: %s\n', kind{1}, strjoin(types), mat2str(draws, 8));
    if ~all(restored) || any(strcmp(types, 'twister')) || numel(unique(draws)) ~= 4
        bad_streams{end+1} = kind{1};
    end
    ran{end+1} = kind{1};
    for i = 1:4
        fprintf('%s pass %d: %s\n', kind{1}, i, strjoin(labels(masks(:,i))));
        mismatches = mismatches + ~isequal(masks(:,i), serial);
    end
end
fprintf('Pools run: %s\n', strjoin(ran, ', '));
assert(mismatches == 0, '%d parallel masks differ from the serial run.', mismatches);
assert(isempty(bad_streams), 'Worker streams changed on %s.', strjoin(bad_streams, ', '));
disp('test_clean_channels_parfor passed');
end
