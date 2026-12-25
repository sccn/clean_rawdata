function test_riemannian_nogui
% Riemannian ASR must find manopt after eeglab nogui (#62).

plugin_dir = fileparts(fileparts(mfilename('fullpath')));
assert(strcmp(fileparts(which('clean_asr')), plugin_dir), ...
    'clean_asr on path is not from the tested plugin folder');
assert(~isempty(which('eeglab')), ...
    'Add EEGLAB to the path and run eeglab nogui before this test');
manopt_dir = fullfile(plugin_dir, 'manopt');
factory = fullfile(manopt_dir, 'manopt', 'manifolds', 'grassmann', 'grassmannfactory.m');
assert(exist(factory, 'file') == 2, ...
    'The manopt submodule is empty. Run git submodule update --init manopt');

oldpath = path;
restore = onCleanup(@() path(oldpath));
manopt_paths = @(entries) entries(startsWith(entries, manopt_dir));
dirs = manopt_paths(strsplit(path, pathsep));
if ~isempty(dirs)
    rmpath(dirs{:});
end
assert(isempty(which('grassmannfactory')), 'Another manopt is on the path');

sample_dir = fullfile(fileparts(which('eeglab')), 'sample_data');
evalc('EEG = pop_loadset(''filename'', ''eeglab_data.set'', ''filepath'', sample_dir);');
% At a cutoff of 20 Riemannian ASR leaves this recording unchanged.
opts = {'FlatlineCriterion', 'off', 'ChannelCriterion', 'off', 'LineNoiseCriterion', 'off', ...
    'Highpass', 'off', 'BurstCriterion', 2, 'WindowCriterion', 'off', 'BurstRejection', 'off'};

evalc('nogui = pop_clean_rawdata(EEG, opts{:}, ''Distance'', ''Riemannian'');');
assert(strcmp(which('grassmannfactory'), factory), 'Expected the plugin copy of manopt');
assert(~isequal(nogui.data, EEG.data), 'Riemannian ASR did not change the sample data');
dirs = manopt_paths(strsplit(path, pathsep));

rmpath(dirs{:});
fig = figure('visible', 'off');
uimenu(fig, 'tag', 'tools');
eegplugin_clean_rawdata(fig, struct('check_data', ''), struct('new_and_hist', ''));
close(fig);
gui_dirs = manopt_paths(strsplit(path, pathsep));
assert(numel(gui_dirs) == 5 && isequal(gui_dirs, dirs), ...
    'Expected the same five manopt folders in the same order');
evalc('gui = pop_clean_rawdata(EEG, opts{:}, ''Distance'', ''Riemannian'');');
assert(isequal(nogui.data, gui.data), 'Riemannian results differ after menu setup');

rmpath(gui_dirs{:});
evalc('pop_clean_rawdata(EEG, opts{:}, ''Distance'', ''Euclidian'');');
assert(isempty(manopt_paths(strsplit(path, pathsep))), 'Euclidian ASR added manopt to the path');

disp('test_riemannian_nogui passed')
