%%----------------------------------------------------
%% 录辅助接口
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(replay_hall_lib).
-export([
    get_role_replay/1
    ,get_replay_info/1
    ,list_replay_info/1
    ,list_type_replay/1
]).
-include("common.hrl").
-include("role.hrl").
-include("replay_hall.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 获取角色录像信息
-spec get_role_replay(tuple()) -> ok.
get_role_replay(Key) ->
    case ets:lookup(replay_role, Key) of 
        [I] -> I;
        _ -> #replay_role{key = Key}
    end.

%% @doc 获取录像基本信息
-spec get_replay_info(pos_integer()) -> {ok, #replay_info{}} | false.
get_replay_info(ReplayId) ->
    Tab = combat_replay_mgr:replay_info_tab(ReplayId),
    case ets:lookup(Tab, ReplayId) of 
        [I] -> {ok, I};
        _ -> 
            StatTab = combat_replay_mgr:replay_stat_tab(ReplayId),
            case catch dets:lookup(StatTab, ReplayId) of 
                [#replay_stat{like = Like, share = Share, play = Play, collect = Collect}] ->
                    case replay_hall_file:load_replay_info(ReplayId) of 
                        {ok, I = #replay_info{}} ->
                            ?DEBUG("从文件中加载数据:~w", [ReplayId]),
                            NewI = I#replay_info{like = Like, share = Share, play = Play, collect = Collect},
                            ets:insert(Tab, NewI),
                            replay_hall_mgr:info({loaded_replay_info, ReplayId}),
                            {ok, NewI};
                        _ ->
                            false 
                    end;
                _ ->
                    case dets:lookup(Tab, ReplayId) of 
                        [I = #replay_info{a_plist = [], b_plist = []}] -> 
                            case replay_hall_file:load_replay_info(ReplayId) of 
                                {ok, #replay_info{a_plist = APlist, b_plist = BPlist, ext = Ext}} ->
                                    ?DEBUG("从文件中加载数据:~w", [ReplayId]),
                                    NewI = I#replay_info{a_plist = APlist, b_plist = BPlist, ext = Ext},
                                    ets:insert(Tab, NewI),
                                    dets:delete(Tab, ReplayId),
                                    replay_hall_mgr:info({loaded_replay_info, ReplayId}),
                                    {ok, NewI};
                                _ ->
                                    false 
                            end;
                        [I = #replay_info{like = Like, share = Share, play = Play, collect = Collect}] -> 
                            catch dets:insert(StatTab, #replay_stat{id = ReplayId, like = Like, share = Share, play = Play, collect = Collect}),
                            replay_hall_file:save_replay_info(I),
                            ets:insert(Tab, I),
                            dets:delete(Tab, ReplayId),
                            replay_hall_mgr:info({loaded_replay_info, ReplayId}),
                            {ok, I};
                        _ -> 
                            false 
                    end
            end
    end.

%% @doc 获取录像信息
-spec list_replay_info(list()) -> list().
list_replay_info(Ids) ->
    do_list_replay_info(Ids, []).
do_list_replay_info([], L) ->
    L;
do_list_replay_info([ReplayId | T], L) ->
    case get_replay_info(ReplayId) of 
        {ok, R} ->
            do_list_replay_info(T, [R | L]);
        _ ->
            do_list_replay_info(T, L) 
    end.

%% @doc 获取指定类型录像
-spec list_type_replay(pos_integer()) -> list().
list_type_replay(Type) ->
    ets:match_object(replay, #replay{type = Type, _ = '_'}).
