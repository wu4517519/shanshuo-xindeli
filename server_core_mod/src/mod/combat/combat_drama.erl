%%%-------------------------------------------------------------------
%%% @author liwl <assistabc@qq.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 战斗剧情
%%% @end
%%% Created :  2 Jun 2017 by liwl <assistabc@qq.com>
%%%-------------------------------------------------------------------
-module(combat_drama).

%% API
-export([
         to/1
         , handle/2
         , finish/3
         , combat_end/2
         , drama_finish/2
         , time_left/1
         , del_do_list/2
         , push_guide/2
        ]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("combat.hrl").
-include("drama.hrl").
-include("trigger.hrl").

%%%===================================================================
%%% GM命令
%%%===================================================================

-export([gm_finish/2]).
gm_finish(#role{combat_pid = CombatPid, id = Rid, name = _Name}, DramaBid) when is_pid(CombatPid)->
    ?DEBUG("[~ts]GM剧情播放完成:~w", [_Name, DramaBid]),
    gen_fsm:send_all_state_event(CombatPid, {gm_drama_finish, Rid, DramaBid}),
    ok;
gm_finish(_Role, _DramaBid) -> ok.


%%%===================================================================
%%% API
%%%===================================================================

%% @doc 推送引导播放
push_guide(Rid, #combat{combat_roles = Roles, combat_drama = #combat_drama{guide_list = [GuideId | _]}}) ->
    case lists:keyfind(Rid, #combat_role.id, Roles) of 
        #combat_role{name = _Name, conn_pid = ConnPid, watching = ?true} ->
            ?DEBUG("~ts==>push_combat_guideId:~w", [_Name, GuideId]),
            role:pack_send(ConnPid, 11120, {GuideId, 0});
        _ -> skip 
    end;
push_guide(_Rid, _Combat) -> skip.

%% @doc 将角色剧情数据转换为战斗中的剧情数据
-spec to(#role{}) -> #combat_drama{}.
to(#role{id = Rid, m_drama = #m_drama{combat_list = CombatDoL}}) ->
    #combat_drama{id = Rid, combat_list = CombatDoL}.

%% @doc 计算剧情超时时间
time_left(#combat{combat_drama = #combat_drama{ts = undefined}}) ->
    0;
time_left(#combat{combat_drama = #combat_drama{ts = Ts}}) ->
    date:time_left(?sec_ms(?COMBAT_DRAMA_TIMEOUT), Ts);
time_left(_Combat) -> 0.

%% @doc 战斗剧情触发
handle(Combat = #combat{combat_drama = CombatDrama = #combat_drama{id = Rid, combat_list = CombatDoL, play_list = PlayL}, combat_roles = Roles}, Label) ->
    case lists:keyfind(Rid, #combat_role.id, Roles) of
        %% #combat_role{is_auto = true} ->
        %%     ok;
        CombatRole = #combat_role{} ->
            case event(CombatDoL, Label, Combat, CombatRole, []) of
                AddL = [_ | _] ->
                    ?DEBUG("[~ts]【战斗剧情触发】===========> [AddL:~w] label:~w", [CombatRole#combat_role.name, AddL, Label]),
                    NewPlayL = PlayL ++ AddL,
                    NewCombatDrama = CombatDrama#combat_drama{play_list = NewPlayL, next = in_ready, timeout = ?READY_TIMEOUT, ts = erlang:timestamp()},
                    role_drama(CombatRole, AddL),
                    {ok, Combat#combat{combat_drama = NewCombatDrama}};
                _False ->
                    ?DEBUG("[~ts]【战斗剧情】===========>False:~w label:~w", [CombatRole#combat_role.name, _False, Label]),
                    ok
            end;
        _ ->
            ?ERR("无法找到战斗剧情触发者[Rid:~w] label:~w", [Rid, Label]),
            ok
    end;
handle(_Combat, _Label) ->
    ok.

%% @doc 完成剧情
finish(Combat = #combat{combat_drama = CombatDrama = #combat_drama{guide_list = GuideList, next = Next, timeout = Timeout}}, _Rid, {guide_finish, GuideId}) ->
    ?DEBUG("引导播放完成===========~w, ~w", [GuideId, GuideList]),
    case GuideList of 
        [GuideId | _] -> 
            NewCombat = Combat#combat{combat_drama = CombatDrama#combat_drama{guide_list = []}},
            {next, Next, Timeout, NewCombat};
        _ ->
            {next, in_drama, time_left(Combat), Combat}
    end;
finish(Combat = #combat{combat_drama = CombatDrama = #combat_drama{id = Rid, play_list = PlayL, next = Next, timeout = Timeout, guide_list = GuideList}, combat_roles = Roles}, Rid, DramaId) ->
    case lists:keyfind(Rid, #combat_role.id, Roles) of
        #combat_role{name = _CombatName} ->
            case lists:member(DramaId, PlayL) of
                true ->
                    NewGuideList = 
                    case drama_data:get(DramaId) of 
                        #drama_data{act = Acts} ->
                            case lists:reverse(Acts) of 
                                [{play_guide, GuideId} | _] -> 
                                    ?DEBUG("============~w", [GuideId]),
                                    [GuideId];
                                _ -> GuideList 
                            end;
                        _ -> GuideList 
                    end,
                    case lists:delete(DramaId, PlayL) of
                        [] ->
                            NewCombatDrama = CombatDrama#combat_drama{play_list = [], guide_list = NewGuideList},
                            NewCombat = del_do_list(DramaId, Combat#combat{combat_drama = NewCombatDrama}),
                            case Next of
                                stop ->
                                    ?DEBUG("[~ts] 完成剧情Id:~w", [_CombatName, DramaId]),
                                    {stop, NewCombat};
                                _ ->
                                    case NewGuideList of 
                                        [GuideId1 | _] -> %% 还有引导需要播放
                                            combat:notify_all(Roles, proto_lib:pack(11120, {GuideId1, 0})),
                                            {next, in_drama, time_left(NewCombat), NewCombat};
                                        _ -> 
                                            ?DEBUG("[~ts] 完成剧情Id:~w", [_CombatName, DramaId]),
                                            {next, Next, Timeout, NewCombat}
                                    end
                            end;
                        NewPlayL = [_ | _] ->
                            ?DEBUG("[~ts] 完成剧情Id:~w, NewPlayL:~w", [_CombatName, DramaId, NewPlayL]),
                            NewCombatDrama = CombatDrama#combat_drama{play_list = NewPlayL, ts = erlang:timestamp(), guide_list = NewGuideList},
                            NewCombat = del_do_list(DramaId, Combat#combat{combat_drama = NewCombatDrama}),
                            {next, in_drama, time_left(NewCombat), NewCombat}
                    end;
                false ->
                    ?DEBUG("[~ts] 完成剧情Id:~w, PlayL:~w", [_CombatName, DramaId, PlayL]),
                    {next, in_drama, time_left(Combat), Combat}
            end;
        _ ->
            ?DEBUG("不是[RoleId:~w]的剧情Id:~w", [Rid, DramaId]),
            {next, in_drama, time_left(Combat), Combat}
    end;
finish(Combat, _Rid, _DramaId) ->
    {next, in_drama, time_left(Combat), Combat}.

%% @doc 战斗结束
combat_end(Combat = #combat{combat_drama = CombatDrama = #combat_drama{id = Rid, combat_list = CombatDoL, play_list = PlayL}, combat_roles = Roles}, Winner) ->
    case lists:keyfind(Rid, #combat_role.id, Roles) of
        CombatRole = #combat_role{}  ->
            case event(CombatDoL, stop, Combat, CombatRole, []) of
                AddL = [_ | _] ->
                    ?DEBUG("[~ts]【战斗剧情:战斗结束剧情】===========> [AddL:~w]", [CombatRole#combat_role.name, AddL]),
                    NewPlayL = PlayL ++ AddL,
                    NewCombatDrama = CombatDrama#combat_drama{play_list = NewPlayL, next = stop, winner = Winner, ts = erlang:timestamp()},
                    role_drama(CombatRole, AddL),
                    {ok, Combat#combat{combat_drama = NewCombatDrama}};
                _ ->
                    ok
            end;
        _ ->
            ok
    end;
combat_end(_Combat, _Winner) -> ok.

%% @doc 剧情播放完成
drama_finish(#role{combat_pid = CombatPid, id = Rid, name = _Name}, DramaBid) when is_pid(CombatPid)->
    ?DEBUG("[~ts]剧情播放完成:~w", [_Name, DramaBid]),
    combat:drama_finish(CombatPid, Rid, DramaBid),
    ok;
drama_finish(_Role, _DramaBid) -> ok.

%% @doc 删除播放列表中的剧情
del_do_list(DramaId, Combat = #combat{combat_drama = CombatDrama = #combat_drama{combat_list = CombatDoL}}) ->
    NewCombatDoL = lists:keydelete(DramaId, #drama.id, CombatDoL),
    Combat#combat{combat_drama = CombatDrama#combat_drama{combat_list = NewCombatDoL}};
del_do_list(_DramaId, Combat) ->
    Combat.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 异步通知角色播放剧情
role_drama(#combat_role{pid = Pid}, DramaIds) ->
    role:apply(async, Pid, {drama, append_play, [DramaIds]}),
    ok.

%% @doc 可以触发的战斗剧情
event([], _Step, _Combat, _CombatRole, Acc) -> lists:reverse(Acc);
event([#drama{id = DramaId, act_idx = 0} | Rest], Step, Combat, CombatRole, Acc) ->
    case drama_data:get(DramaId) of
        Data = #drama_data{act_cond = ActCond} ->
            Evt = make_event(Data, Step, Combat, CombatRole),
            case drama_cond:check(ActCond, Evt, CombatRole) of
                true ->
                    event(Rest, Step, Combat, CombatRole, [DramaId | Acc]);
                false ->
                    %% case DramaId =:= 30040 of true -> ?DEBUG("====DramaId:~w Cond:~w Evt:~w CombatRole:~w", [DramaId, ActCond, Evt, CombatRole]); _ -> skip end,
                    event(Rest, Step, Combat, CombatRole, Acc)
            end;
        _ ->
            event(Rest, Step, Combat, CombatRole, Acc)
    end;
event([#drama{id = DramaId, act_idx = ActIdx} | Rest], Step, Combat, CombatRole = #combat_role{name = Name}, Acc) ->
    ?ERR("[~ts]重复触发战斗剧情[DramaId:~w][ActIdx:~w]", [Name, DramaId, ActIdx]),
    event(Rest, Step, Combat, CombatRole, Acc);
event([#drama{id = DramaId, act_idx = ActIdx} | Rest], Step, Combat, FightObj = #fight_object{object_name = Name}, Acc) ->
    ?ERR("[~ts]重复触发战斗剧情[DramaId:~w][ActIdx:~w]", [Name, DramaId, ActIdx]),
    event(Rest, Step, Combat, FightObj, Acc).

%% @doc 创建触发事件
make_event(_Data, Step, #combat{type = Type, ext_args = ExtArgs, round = Round}, _CombatRole) ->
    #evt_combat_drama{type = Type, ext = ExtArgs, step = Step, round = Round, base_ids = []}.
