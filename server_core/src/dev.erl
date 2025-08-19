%%----------------------------------------------------
%% 开发工具
%%
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(dev).
-export([
        get_all_erl/0
        ,file_list/2
        ,m/0
        ,m/1
        ,u/0
        ,u/1
        ,u/2
    ]
).

-include_lib("kernel/include/file.hrl").
-include("common.hrl").

%% @doc 编译并热更新模块(使用标准调试模式)
-spec m() -> ok.
m() ->
    m(main),
    m(tester),
    m(data).
m(main) ->
    make(main, [{d, debug}, {d, disable_auth}, {d, enable_gm_cmd}]);
m(tester) ->
    make(tester, [{d, dbg_tester}, {d, disable_auth}, {d, enable_gm_cmd}]);
m(data) ->
    make(data, []);
m(battle) ->
    make(battle, []);
m(data_and_battle) ->
    make(data, []),
    make(battle, []).

%% @doc 编译并更新模块
%% 有效编译参数:
%% <ul>
%% <li>debug            开启debug模式，打开宏?DEBUG的输出</li>
%% <li>dbg_sql          开启数据库调试模式，打印所有的SQL查询信息</li>
%% <li>dbg_socket       开启socket调试模式，打印所有收发的socket数据</li>
%% <li>dbg_lag          开启网络延时模拟，波动延时为100~300</li>
%% <li>enable_gm_cmd    开启GM命令</li>
%% <li>disable_auth     关闭ticket验证</li>
%% </ul>
-spec make(atom() | string(), list()) -> ok.
make(main, Param) ->
    make(sys_env:get(code_path), Param);
make(data, Param) ->
    make(sys_env:get(code_path) ++ "/src/data", Param);
make(battle, Param) ->
    make(sys_env:get(code_path) ++ "/src/battle", Param);
make(tester, Param) ->
    make(sys_env:get(code_path) ++ "/tester", Param);
make(Path, Param) ->
    util:cn("### 正在编译(~ts)，参数:~w~n", [Path, Param]),
    file:set_cwd(Path),
    case make:all(Param) of
        up_to_date -> do_up([], false);
        _ -> ignore
    end,
    file:set_cwd(sys_env:get(root)).

%% @doc 热更新所有模块(非强制)
-spec u() -> ok.
u() ->
    do_up([], false).

%% @doc 热更新所有模块(强制更新)
%% <ul>
%% <li>force 强制更新所有模块</li>
%% <li>[atom()] 非强制更新指定模块</li>
%% </ul>
-spec u(Options) -> ok when
    Options :: force | [atom()].
u(force) ->
    do_up([], true);
u(ModList) when is_list(ModList) ->
    do_up(ModList, false).

%% @doc 热更新指定模块(强制更新)
-spec u([atom()], F::force) -> ok.
u(ModList, force) when is_list(ModList) ->
    do_up(ModList, true).

%% @doc 获取所有*.erl文件
%% <div>注意：对于没有访问权限的文件将不在出现在此列表中</div>
-spec get_all_erl() -> FileList | {error, term()} when
    FileList :: [{FileName, FilePath}],
    FileName :: string(),
    FilePath :: string().
get_all_erl() ->
    {ok, Cwd} = file:get_cwd(),
    Dir = Cwd ++ "src",
    case file:list_dir(Dir) of
        {ok, L} ->
            {ok, file_filter(L, Dir, ".erl", [])};
        _Other ->
            {error, _Other}
    end.

%% @doc 获取指定目录下指定类型的文件(包括子目录)
-spec file_list(Dir, Ext) -> {ok, FileList} | {error, Why} when
    Dir :: string(),
    Ext :: string(),
    FileList :: [{FilePath, FileName}],
    Why :: term(),
    FilePath :: string(),
    FileName :: string().
file_list(Dir, Ext) ->
    %% ?DEBUG("搜索目录[~ts]下的所有\"~ts\"文件", [Dir, Ext]),
    case file:list_dir(Dir) of
        {error, Reason} -> {error, Reason};
        {ok, L} -> {ok, file_filter(L, Dir, Ext, [])}
    end.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 执行更新
do_up(L, F) ->
    util:cn("--- ~w正在热更新节点: ~w ---~n", [erlang:localtime(), node()]),
    Args = case {L, F} of
        {[], false}         -> [];
        {[], true}          -> [force];
        {[_H | _T], false}  -> [L];
        {[_H | _T], true}   -> [L, force]
    end,
    print_up(apply(sys_code, up, Args)).

%% 显示更新结果
print_up([]) -> ?P("~n");
print_up([{M, ok} | T]) ->
    util:cn("# 加载模块成功: ~p~n", [M]),
    print_up(T);
print_up([{M, {error, Reason}} | T]) ->
    util:cn("* 加载模块失败[~p]: ~p~n", [M, Reason]),
    print_up(T).

%% 文件过滤，查找指定目录下的所有文件(包括子目录)，返回指定扩展名的文件列表
file_filter([], _Dir, _Ext, List) -> List;
file_filter([H | T], Dir, Ext, List) ->
    F = Dir ++ "/" ++ H,
    NewList = case file:read_file_info(F) of
        {ok, I} ->
            if
                I#file_info.type =:= directory ->
                    case file:list_dir(F) of
                        {ok, L} ->
                            D = Dir ++ "/" ++ H,
                            List ++ file_filter(L, D, Ext, []);
                        _Err ->
                            io:format("error in list directory:~p~n", [_Err]),
                            List
                    end;
                I#file_info.type =:= regular ->
                    case filename:extension(F) =:= Ext of
                        true ->
                            List ++ [{filename:basename(filename:rootname(F)), F}];
                        false ->
                            List
                    end;
                true ->
                    List
            end;
        _Other ->
            io:format("error in read_file_info:~p ~w~n", [F, _Other]),
            List
    end,
    file_filter(T, Dir, Ext, NewList).
