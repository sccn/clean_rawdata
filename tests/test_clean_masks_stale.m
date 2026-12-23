function test_clean_masks_stale
% Regression test for stale clean_channel_mask and clean_sample_mask (#55).

plugin_dir = fileparts(fileparts(mfilename('fullpath')));
assert(strcmp(fileparts(which('clean_windows')), plugin_dir), ...
    'clean_windows on path is not from the tested plugin folder');
assert(~isempty(which('eeglab')), ...
    'Add EEGLAB to the path and run eeglab nogui before this test');

sample_dir = fullfile(fileparts(which('eeglab')), 'sample_data');
evalc('EEG0 = pop_loadset(''filename'', ''eeglab_data.set'', ''filepath'', sample_dir);');

GUI = {'FlatlineCriterion', 5, 'ChannelCriterion', 0.8, 'LineNoiseCriterion', 4, ...
    'Highpass', [0.25 0.75], 'BurstCriterion', 20, 'WindowCriterion', 0.25, ...
    'BurstRejection', 'on', 'Distance', 'Euclidian', ...
    'WindowCriterionTolerances', [-Inf 7]};
evalc('CLEAN = clean_artifacts(EEG0, GUI{:});');
assert(CLEAN.nbchan == 30 && CLEAN.pnts == 30314, ...
    'setup: expected CLEAN to have 30 channels and 30314 samples');
assert(nnz(CLEAN.etc.clean_channel_mask) == 30 && numel(CLEAN.etc.clean_channel_mask) == 32, ...
    'setup: expected CLEAN channel mask 30 of 32');
assert(nnz(CLEAN.etc.clean_sample_mask) == 30314 && numel(CLEAN.etc.clean_sample_mask) == 30504, ...
    'setup: expected CLEAN sample mask 30314 of 30504');

evalc('S_chan = pop_select(CLEAN, ''nochannel'', [1 2]);');
evalc('S_time = pop_select(CLEAN, ''time'', [10 100]);');
evalc('S_interp = pop_interp(CLEAN, EEG0.chanlocs);');
evalc('S_rej = eeg_eegrej(CLEAN, [1000 2000]);');
evalc('S_resamp = pop_resample(CLEAN, 100);');

stale_sets = {S_chan, S_time, S_interp, S_rej, S_resamp};
stale_names = {'nochannel', 'time', 'pop_interp', 'eeg_eegrej', 'pop_resample'};
stale_fields = {'clean_channel_mask', 'clean_sample_mask', 'clean_channel_mask', ...
    'clean_sample_mask', 'clean_sample_mask'};

% 1. Viewer, one dataset
for k = 1:numel(stale_sets)
    S = stale_sets{k}; %#ok<NASGU>
    evalc('vis_artifacts(S);');
    close(gcf);
end

% 2. Viewer, two datasets
txt = evalc('[ho, hn] = vis_artifacts(S_chan, EEG0);'); %#ok<ASGLU>
assert(numel(hn) == 32, 'viewer two-dataset nochannel: expected 32 lines in hn');
nan_lines = false(1, 32);
for c = 1:32
    nan_lines(c) = all(isnan(get(hn(c), 'YData')));
end
close(gcf);
assert(isequal(sort({EEG0.chanlocs(nan_lines).labels}), sort({'EOG1', 'T8', 'FPz', 'F3'})), ...
    'viewer two-dataset nochannel: expected all-NaN lines at EOG1, T8, FPz, F3');
assert(~isempty(strfind(txt, 'out of date')), ...
    'viewer two-dataset nochannel: expected out of date message');

txt = evalc('[ho, hn] = vis_artifacts(S_interp, EEG0);');
assert(numel(hn) == 32, 'viewer two-dataset pop_interp: expected 32 lines in hn');
nan_lines = false(1, 32);
for c = 1:32
    nan_lines(c) = all(isnan(get(hn(c), 'YData')));
end
close(gcf);
assert(~any(nan_lines), 'viewer two-dataset pop_interp: expected no all-NaN lines');
assert(~isempty(strfind(txt, 'out of date')), ...
    'viewer two-dataset pop_interp: expected out of date message');

for k = [2 4 5]
    S = stale_sets{k}; %#ok<NASGU>
    raised = false;
    try
        evalc('[ho, hn] = vis_artifacts(S, EEG0);');
        close(gcf);
    catch err
        raised = true;
        assert(strcmp(err.identifier, 'vis_artifacts:cannot_align'), ...
            sprintf('viewer two-dataset %s: expected vis_artifacts:cannot_align, got %s', ...
            stale_names{k}, err.identifier));
    end
    assert(raised, sprintf('viewer two-dataset %s: expected vis_artifacts:cannot_align', stale_names{k}));
end

% 3. Same result as a dataset without stale masks (and fresh data/labels without either mask)
opt_sets = {GUI, {}};
opt_names = {'GUI', 'defaults'};
for k = 1:numel(stale_sets)
    S = stale_sets{k};
    sfield = stale_fields{k};
    F_unstale = S;
    F_unstale.etc = rmfield(F_unstale.etc, sfield);
    F_fresh = S;
    F_fresh.etc = rmfield(F_fresh.etc, {'clean_channel_mask', 'clean_sample_mask'});
    for m = 1:numel(opt_sets)
        opts = opt_sets{m}; %#ok<NASGU>
        txt = evalc('outS = clean_artifacts(S, opts{:});');
        evalc('outU = clean_artifacts(F_unstale, opts{:});');
        evalc('outF = clean_artifacts(F_fresh, opts{:});');
        tag = sprintf('fresh-compare %s (%s)', stale_names{k}, opt_names{m});
        assert(~isempty(strfind(txt, 'out of date')), [tag ': expected out of date message']);
        assert(isequal(outS.data, outU.data) && isequal(outS.data, outF.data), ...
            [tag ': data mismatch']);
        assert(isequal({outS.chanlocs.labels}, {outU.chanlocs.labels}) ...
            && isequal({outS.chanlocs.labels}, {outF.chanlocs.labels}), ...
            [tag ': channel labels mismatch']);
        assert_same_masks(outS.etc, outU.etc, [tag ': mask mismatch vs unstale control']);
        assert(isfield(outS.etc, sfield) == isfield(outF.etc, sfield), ...
            [tag ': stale mask presence mismatch vs fresh control']);
        if isfield(outS.etc, sfield)
            assert(isequal(outS.etc.(sfield), outF.etc.(sfield)), ...
                [tag ': stale mask value mismatch vs fresh control']);
        end
    end
end

evalc('S_both = pop_select(S_chan, ''time'', [10 100]);');
F_both = S_both;
F_both.etc = rmfield(F_both.etc, {'clean_channel_mask', 'clean_sample_mask'});
for m = 1:numel(opt_sets)
    opts = opt_sets{m}; %#ok<NASGU>
    txt = evalc('outS = clean_artifacts(S_both, opts{:});');
    evalc('outF = clean_artifacts(F_both, opts{:});');
    tag = sprintf('fresh-compare both-stale (%s)', opt_names{m});
    assert(~isempty(strfind(txt, 'out of date')), [tag ': expected out of date message']);
    assert(isequal(outS.data, outF.data), [tag ': data mismatch']);
    assert(isequal({outS.chanlocs.labels}, {outF.chanlocs.labels}), [tag ': labels mismatch']);
    assert_same_masks(outS.etc, outF.etc, [tag ': masks mismatch']);
end

% 4. No silent change of method
chan_only = {'FlatlineCriterion', 'off', 'LineNoiseCriterion', 'off', ...
    'BurstCriterion', 'off', 'WindowCriterion', 'off'};
evalc('R0 = clean_artifacts(EEG0, ''ChannelCriterion'', 0.85, chan_only{:});');
assert(R0.nbchan == 31 && nnz(R0.etc.clean_channel_mask) == 31 ...
    && numel(R0.etc.clean_channel_mask) == 32, ...
    'recipe step 1: expected mask 31 of 32');
assert(isequal(setdiff({EEG0.chanlocs.labels}, {R0.chanlocs.labels}), {'EOG1'}), ...
    'recipe step 1: expected EOG1 removed');
evalc('S_rec = pop_select(R0, ''nochannel'', {''FPz''});');
txt = evalc('R1 = clean_artifacts(S_rec, ''ChannelCriterion'', 0.9, chan_only{:});');
assert(R1.nbchan == 29, 'recipe step 3: expected 29 channels');
assert(isequal(setdiff({S_rec.chanlocs.labels}, {R1.chanlocs.labels}), {'EOG2'}), ...
    'recipe step 3: expected EOG2 removed');
assert(isfield(R1.etc, 'clean_channel_mask') && nnz(R1.etc.clean_channel_mask) == 29 ...
    && numel(R1.etc.clean_channel_mask) == 30, ...
    'recipe step 3: expected mask 29 of 30');
assert(isempty(strfind(txt, 'location-free')), ...
    'recipe step 3: unexpected location-free fallback');
assert(~isempty(strfind(txt, 'out of date')), ...
    'recipe step 3: expected out of date message');

% 5. Step functions called directly on the stale dataset of the recipe
txt = evalc('C1 = clean_channels(S_rec, 0.9, 100);');
assert(isfield(C1.etc, 'clean_channel_mask') && numel(C1.etc.clean_channel_mask) == 30 ...
    && nnz(C1.etc.clean_channel_mask) == C1.nbchan, ...
    'clean_channels direct: expected mask length 30 fitting channels');
assert(~isempty(strfind(txt, 'out of date')), ...
    'clean_channels direct: expected out of date message');

S_flat = S_rec;
S_flat.data(5, :) = 0;
txt = evalc('C2 = clean_flatlines(S_flat);');
assert(C2.nbchan == 29 && isfield(C2.etc, 'clean_channel_mask') ...
    && nnz(C2.etc.clean_channel_mask) == 29 && numel(C2.etc.clean_channel_mask) == 30, ...
    'clean_flatlines direct: expected 29 channels and mask 29 of 30');
assert(~isempty(strfind(txt, 'out of date')), ...
    'clean_flatlines direct: expected out of date message');

txt = evalc('C3 = clean_channels_nolocs(S_rec, 0.9, 0.1);');
assert(isfield(C3.etc, 'clean_channel_mask') && numel(C3.etc.clean_channel_mask) == 30 ...
    && nnz(C3.etc.clean_channel_mask) == C3.nbchan, ...
    'clean_channels_nolocs direct: expected mask length 30 fitting channels');
assert(~isempty(strfind(txt, 'out of date')), ...
    'clean_channels_nolocs direct: expected out of date message');

% 6. clean_windows on stale time selection
txt = evalc('W1 = clean_windows(S_time, 0.1, [-Inf 4]);');
assert(W1.pnts == 7295 && isfield(W1.etc, 'clean_sample_mask') ...
    && nnz(W1.etc.clean_sample_mask) == 7295 && numel(W1.etc.clean_sample_mask) == 11521, ...
    'clean_windows stale: expected 7295 samples and mask 7295 of 11521');
assert(~isempty(strfind(txt, 'out of date')), ...
    'clean_windows stale: expected out of date message');

% 7. Masks that fit are not touched
txt = evalc('W_fit = clean_windows(CLEAN, 0.1, [-Inf 4]);');
assert(W_fit.pnts == 26239 && isfield(W_fit.etc, 'clean_sample_mask') ...
    && nnz(W_fit.etc.clean_sample_mask) == 26239 && numel(W_fit.etc.clean_sample_mask) == 30504, ...
    'clean_windows fitting: expected mask 26239 of 30504');
assert(isempty(strfind(txt, 'out of date')), ...
    'clean_windows fitting: unexpected out of date message');

txt = evalc('C_fit = clean_artifacts(CLEAN, GUI{:});');
assert(C_fit.nbchan == 30 && C_fit.pnts == 30061, ...
    'clean_artifacts fitting: expected 30 channels and 30061 samples');
assert(isfield(C_fit.etc, 'clean_channel_mask') && nnz(C_fit.etc.clean_channel_mask) == 30 ...
    && numel(C_fit.etc.clean_channel_mask) == 32, ...
    'clean_artifacts fitting: expected channel mask 30 of 32');
assert(isfield(C_fit.etc, 'clean_sample_mask') && nnz(C_fit.etc.clean_sample_mask) == 30061 ...
    && numel(C_fit.etc.clean_sample_mask) == 30314, ...
    'clean_artifacts fitting: expected sample mask 30061 of 30314');
assert(isempty(strfind(txt, 'out of date')), ...
    'clean_artifacts fitting: unexpected out of date message');

% 8. Ignored channel
evalc('C_ign = clean_artifacts(CLEAN, GUI{:}, ''channels_ignore'', {''EOG2''});');
if isfield(C_ign.etc, 'clean_channel_mask')
    assert(nnz(C_ign.etc.clean_channel_mask) == size(C_ign.data, 1), ...
        'channels_ignore: clean_channel_mask does not fit output data');
end
if isfield(C_ign.etc, 'clean_sample_mask')
    assert(nnz(C_ign.etc.clean_sample_mask) == size(C_ign.data, 2) * size(C_ign.data, 3), ...
        'channels_ignore: clean_sample_mask does not fit output data');
end

disp('test_clean_masks_stale passed');
end

function assert_same_masks(etc1, etc2, msg)
fields = {'clean_channel_mask', 'clean_sample_mask'};
for i = 1:numel(fields)
    f = fields{i};
    has1 = isstruct(etc1) && isfield(etc1, f);
    has2 = isstruct(etc2) && isfield(etc2, f);
    assert(has1 == has2, [msg ' (presence of ' f ')']);
    if has1
        assert(isequal(etc1.(f), etc2.(f)), [msg ' (value of ' f ')']);
    end
end
end
