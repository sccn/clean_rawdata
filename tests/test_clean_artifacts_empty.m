function test_clean_artifacts_empty
% Burst rejection must not return the original samples when ASR rejects all of them (#64).
plugin_dir = fileparts(fileparts(mfilename('fullpath')));
assert(strcmp(fileparts(which('clean_artifacts')), plugin_dir), ...
    'clean_artifacts on path is not from the tested plugin folder');
assert(~isempty(which('eeglab')), 'Add EEGLAB to the path and run eeglab nogui before this test');
sample_dir = fullfile(fileparts(which('eeglab')), 'sample_data');
evalc('EEG0 = pop_loadset(''filename'', ''eeglab_data.set'', ''filepath'', sample_dir);');
evalc('EEG = pop_select(EEG0, ''point'', [1995 3018]);');

P = {'BurstCriterion', 20, 'BurstRejection', 'on', 'ChannelCriterion', 0.8, ...
    'ChannelCriterionMaxBadTime', 0.5, 'Distance', 'euclidian', 'FlatlineCriterion', 5, ...
    'Highpass', 'off', 'LineNoiseCriterion', 4, 'WindowCriterionTolerances', [-Inf 7]};
labels = {EEG.chanlocs.labels};
keep = ~ismember(labels, {'EOG1', 'FC5', 'Fz', 'P8'});
for criterion = {0.25, 'off'}
    txt = evalc('[O, ~, BUR] = clean_artifacts(EEG, P{:}, ''WindowCriterion'', criterion{1});');
    assert_empty_result(O, txt, labels(keep));
    assert(isequal(O.etc.clean_channel_mask(:), keep(:)), 'Wrong channel mask');
    assert(isequal(size(BUR.data), [28 0]) && BUR.pnts == 0, 'BUR should already be empty');
    if isnumeric(criterion{1})
        evalc('vis_artifacts(O, EEG);');
        close(gcf);
    end
end

evalc('[W, mask] = clean_windows(O);');
assert(isequaln(W, O) && isequal(mask, true(1,0)), 'clean_windows changed the empty recording');

evalc('checked = eeg_checkset(O);');
evalc('stored = eeg_store([], O);');
folder = tempname;
mkdir(folder);
cleanup = onCleanup(@() rmdir(folder, 's')); %#ok<NASGU>
evalc('pop_saveset(O, ''filename'', ''empty.set'', ''filepath'', folder);');
evalc('loaded = pop_loadset(''filename'', ''empty.set'', ''filepath'', folder);');
for result = {checked, stored, loaded}
    assert(isequal(size(result{1}.data), [28 0]) && result{1}.pnts == 0, ...
        'Checking, storing or reloading changed the empty recording size');
end

txt = evalc('O = clean_artifacts(EEG, P{:}, ''Channels'', labels);');
assert_empty_result(O, txt, labels(keep));
assert(~isfield(O.etc, 'clean_channel_mask'), 'Channels should not add a channel mask');
txt = evalc('O = clean_artifacts(EEG, P{:}, ''Channels_ignore'', {''Fz''}, ''WindowCriterion'', ''off'');');
assert_empty_result(O, txt, labels(keep | strcmp(labels, 'Fz')));
txt = evalc('O = pop_clean_rawdata(EEG, P{:});');
assert_empty_result(O, txt, labels(keep));

% Full recording with the GUI settings from test_clean_masks_stale.
GUI = {'FlatlineCriterion', 5, 'ChannelCriterion', 0.8, 'LineNoiseCriterion', 4, ...
    'Highpass', [0.25 0.75], 'BurstCriterion', 20, 'WindowCriterion', 0.25, ...
    'BurstRejection', 'on', 'Distance', 'Euclidian', 'WindowCriterionTolerances', [-Inf 7]};
evalc('O = clean_artifacts(EEG0, GUI{:});');
assert(isequal(size(O.data), [30 30314]) && nnz(O.etc.clean_sample_mask) == 30314 ...
    && numel(O.etc.clean_sample_mask) == 30504, 'Full recording or its sample mask changed');
evalc('O = clean_artifacts(EEG0, GUI{:}, ''Channels_ignore'', {''FPz''});');
assert(isequal(size(O.data), [30 30376]), 'Full recording changed with FPz ignored');
disp('test_clean_artifacts_empty passed');
end

function assert_empty_result(O, txt, labels)
assert(isequal(size(O.data), [numel(labels) 0]) && O.nbchan == numel(labels) && O.pnts == 0, ...
    'Expected the surviving channels and no samples after burst rejection');
assert(~isempty(strfind(txt, 'ASR flagged the whole recording')), 'Missing ASR warning');
assert(O.xmin == 0 && O.xmax == -1/O.srate, 'Wrong time limits');
assert(isequal(O.etc.clean_sample_mask, false(1,1024)), 'Expected all 1024 samples rejected');
assert(isequal({O.chanlocs.labels}, labels), 'Wrong surviving channel labels');
assert(numel(O.event) == 1 && strcmp(O.event.type, 'boundary') ...
    && O.event.latency == 0.5 && O.event.duration == 30504, 'Wrong boundary event');
end
