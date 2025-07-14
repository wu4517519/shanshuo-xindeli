%%%-------------------------------------------------------------------
%%% @author liwl <loptimus2510@gmail.com>
%%% @copyright (C) 2017, liwl
%%% @doc
%%% 剧情
%%% @end
%%% Created :  8 Mar 2017 by liwl <loptimus2510@gmail.com>
%%%-------------------------------------------------------------------
-module(drama).

%% API
-export([
    init/0
    , login/1
    , level_up/2
    , skip/2
    , event/3
    , client_play/3
    , trigger_send/2
    , get_obj/3
    , exec_act/2
    , exec_act/3
    , ready/1
    , append_play/2
    , trigger_send2/2
]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("role_misc.hrl").
-include("condition.hrl").
-include("trigger.hrl").
-include("drama.hrl").
-include("partner.hrl").
-include("log.hrl").
-include("vip.hrl").
-include("assets.hrl").
-include("link.hrl").

%%%===================================================================
%%% GM命令
%%%===================================================================
-export([gm_play/3, gm_skip_all/1, gm_skip/2]).
gm_play(Role = #role{m_drama = MDrama = #m_drama{do_list = DoL, play_list = PlayL, combat_list = CombatDoL}}, Id, Step) ->
    case drama_data:get(Id) of
        Data = #drama_data{} ->
            case is_combat_drama(Data) of
                false ->
                    NRole =
                        case lists:keyfind(Id, #drama.id, DoL) of
                            #drama{act_idx = ActIdx} when ActIdx > 0 -> {ok, Role};
                            Drama = #drama{} ->
                                NewDoL = lists:keyreplace(Id, #drama.id, DoL, Drama#drama{act_idx = Step}),
                                Role#role{m_drama = MDrama#m_drama{play_list = PlayL ++ [Id], do_list = NewDoL}};
                            _ ->
                                Drama = #drama{id = Id, act_idx = Step},
                                Role#role{m_drama = MDrama#m_drama{play_list = PlayL ++ [Id], do_list = [Drama | DoL]}}
                        end,
                    {ok, play_next(NRole)};
                true ->
                    case lists:keyfind(Id, #drama.id, CombatDoL) of
                        Drama = #drama{act_idx = ActIdx} when ActIdx > 0 ->
                            NewCombatDoL = lists:keyreplace(Id, #drama.id, CombatDoL, Drama#drama{act_idx = 0}),
                            NRole = Role#role{m_drama = MDrama#m_drama{play_list = lists:delete(Id, PlayL), combat_list = NewCombatDoL}},
                            {ok, NRole};
                        #drama{} -> {ok, Role};
                        _ ->
                            Drama = #drama{id = Id, act_idx = 0},
                            NRole = Role#role{m_drama = MDrama#m_drama{play_list = lists:delete(Id, PlayL), combat_list = [Drama | CombatDoL]}},
                            ready(NRole)
                    end
            end;
        _ ->
            {reply, util:fbin("剧情[Id:~w]基础数据不存在", [Id])}
    end.

%% @doc 跳过指定Id上限的剧情
gm_skip(Role = #role{m_drama = MDrama = #m_drama{play_list = PlayL, do_list = DoL, finished = FinishL, combat_list = CombatDoL}}, MaxId) ->
    NewMDrama =
        case PlayL of
            [Id | _] ->
                NewDoL = [Drama || Drama = #drama{id = DoId} <- DoL, Id =:= DoId],
                NewCombatDoL = [Drama || Drama = #drama{id = DoId} <- CombatDoL, Id =:= DoId],
                [combat_drama:gm_finish(Role, DoId) || #drama{id = DoId} <- CombatDoL, Id =/= DoId, DoId < MaxId],
                OpenList = [OpenId || OpenId <- drama_data:open_list(), OpenId < MaxId] -- FinishL -- [Id],
                NewFinL = FinishL ++ OpenList,
                MDrama#m_drama{play_list = [Id], do_list = NewDoL, finished = NewFinL, combat_list = NewCombatDoL, guide_list = []};
            _ ->
                [combat_drama:gm_finish(Role, DoId) || #drama{id = DoId} <- CombatDoL, DoId < MaxId],
                OpenList = [OpenId || OpenId <- drama_data:open_list(), OpenId < MaxId] -- FinishL,
                NewFinL = FinishL ++ OpenList,
                MDrama#m_drama{play_list = [], do_list = [], finished = NewFinL, combat_list = [], guide_list = []}
        end,
    Role#role{m_drama = NewMDrama};
gm_skip(Role, _MaxId) ->
    Role.

%% @doc 跳过所有剧情
gm_skip_all(Role = #role{m_drama = MDrama = #m_drama{play_list = PlayL, do_list = DoL, finished = FinishL, combat_list = CombatDoL}}) ->
    NewMDrama =
        case PlayL of
            [Id | _] ->
                NewDoL = [Drama || Drama = #drama{id = DoId} <- DoL, Id =:= DoId],
                NewCombatDoL = [Drama || Drama = #drama{id = DoId} <- CombatDoL, Id =:= DoId],
                [combat_drama:gm_finish(Role, DoId) || #drama{id = DoId} <- CombatDoL, Id =/= DoId],
                OpenList = drama_data:open_list() -- FinishL -- [Id],
                NewFinL = FinishL ++ OpenList,
                MDrama#m_drama{play_list = [Id], do_list = NewDoL, finished = NewFinL, combat_list = NewCombatDoL, guide_list = []};
            _ ->
                [combat_drama:gm_finish(Role, DoId) || #drama{id = DoId} <- CombatDoL],
                OpenList = drama_data:open_list() -- FinishL,
                NewFinL = FinishL ++ OpenList,
                MDrama#m_drama{play_list = [], do_list = [], finished = NewFinL, combat_list = [], guide_list = []}
        end,
    Role#role{m_drama = NewMDrama};
gm_skip_all(Role) ->
    Role.

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 初始化
init() -> #m_drama{}.

%% @doc 登录
login(#role{platform = <<"verifyios">>}) ->
    ok;
login(Role) ->
    ResetRole = #role{m_drama = #m_drama{do_list = DoL}} = reset(Role),
    NRole = set_trigger(DoL, ResetRole),
    set_login_drama(NRole),
    {ok, NRole}.
set_login_drama(#role{m_drama = #m_drama{guide_list = [{GuideId, _, _}]}}) ->
    put(login_guide_id, GuideId); %% 设置登录时的引导ID
set_login_drama(_) ->
    ok.

%% @doc 角色升级
-spec level_up(OldRole::#role{}, #role{}) -> {ok, #role{}}.
level_up(_OldRole, #role{platform = <<"verifyios">>}) ->
    ok;
level_up(OldRole, Role = #role{}) ->
    OpenIds = drama_data:open_list(),
    NRole = levup_open(OpenIds, OldRole, Role),
    {ok, NRole}.

%% @doc 添加升级开放的剧情
levup_open([], _OldRole, Role) -> Role;
levup_open([Id | T], OldRole = #role{lev = OldLev}, Role = #role{lev = Lev}) ->
    case drama_data:get(Id) of
        Data = #drama_data{lev = LevCfg} when Lev >= LevCfg andalso LevCfg > OldLev ->
            NewRole = add_drama(Role, Data),
            levup_open(T, OldRole, NewRole);
        _ ->
            levup_open(T, OldRole, Role)
    end.

%% @doc 初始化客户端剧情
-spec ready(#role{}) -> {ok, #role{}}.
ready(Role = #role{platform = <<"verifyios">>}) ->
    {ok, Role};
ready(Role = #role{m_drama = #m_drama{obj_list = ObjList, do_list = DoL, combat_list = CombatDoL}}) ->
    drama_quest:send_drama_obj_act(Role, ObjList),
    InitRole = init_client_play(DoL ++ CombatDoL, Role),
    FireRole = role_trigger:fire([#evt_cli_loaded{}, #r_evt_role_register_days{}], InitRole),
    {ok, FireRole1} = holiday_lucky_dog_lib:fire(FireRole, evt_cli_loaded, 0),
    %% FireRole = InitRole,
    NewRole = #role{m_drama = MDrama = #m_drama{guide_list = GuideList}} = reset_status(FireRole1),
    %% sys_conn:pack_send(11123, {}),
    NewGuideList = [Guide || Guide <- GuideList, drama_cond:check_guide_cond(element(1, Guide), Role)],
    ?DEBUG("[~ts]需要播放引导:~w", [Role#role.name, NewGuideList]),
    NRole = finish_guide(GuideList -- NewGuideList, NewRole#role{m_drama = MDrama#m_drama{guide_list = NewGuideList}}, ?LS("登录条件检查")),
    {ok, play_next(NRole)}.

%% @doc 初始化客户端剧情播放
init_client_play([], Role) ->
    Role;
init_client_play([_Drama = #drama{id = Id, act_idx = ActIdx} | T], Role = #role{m_drama = MDrama = #m_drama{play_list = PlayList, do_list = DoL, combat_list = CombatDoL}})
    when ActIdx > 0 -> %% 进行中
    case drama_data:get(Id) of
        Data = #drama_data{offline = _OffLine} ->
            NRole = play(Data, Role, ActIdx, 999, true),
            init_client_play(T, NRole);
        _ -> %% 剧情数据已不存在
            Rest = lists:delete(Id, PlayList),
            NewDoL = lists:keydelete(Id, #drama.id, DoL),
            NewCombatDoL = lists:keydelete(Id, #drama.id, CombatDoL),
            NewMDrama = MDrama#m_drama{do_list = NewDoL, combat_list = NewCombatDoL, play_list = Rest},
            NewRole = Role#role{m_drama = NewMDrama},
            init_client_play(T, NewRole)
    end;
init_client_play([_ | T], Role) ->
    init_client_play(T, Role).

%% @doc 跳过剧情
-spec skip(Role :: #role{}, DramaBid :: pos_integer()) -> ok | {ok, #role{}} | {false, Msg :: binary()}.
skip(Role = #role{m_drama = #m_drama{play_list = [DramaBid | _], do_list = DoL, combat_list = CombatDoL}}, DramaBid) ->
    case drama_data:get(DramaBid) of
        Data = #drama_data{is_skip = ?true} ->
            List = case is_combat_drama(Data) of
                       false -> DoL;
                       true -> CombatDoL
                   end,
            case lists:keyfind(DramaBid, #drama.id, List) of
                #drama{} ->
                    NewRole = finish(Role, Data),
                    {ok, NewRole};
                _ ->
                    {false, ?T("没有找到想要跳过的剧情")}
            end;
        _ ->
            {false, ?T("剧情不可跳过")}
    end;
skip(_Role, _DramaBid) ->
    {false, ?T("该剧情未被播放，无法跳过")}.

%% @doc 剧情动作处理
-spec exec_act(#role{}, tuple() | list()) -> {ok, #role{}}.
exec_act(Role, Acts) ->
    exec_act(Role, Acts, true).
exec_act(Role, Acts, Push) ->
    drama_act:reset_act_play_list(),
    NRole = drama_act:do(Acts, Role),
    send_to_client(#drama_data{}, NRole, Push),
    {ok, NRole}.

%% @doc 剧情事件处理（非战斗剧情）
-spec event(Evt :: tuple(), #role{}, DramaId :: pos_integer()) -> ok | remove | {remove, #role{}} | {ok, #role{}}.
event(_Evt, #role{misc = #role_misc{self_charge = ?true}}, _Id) -> 
    remove;
event(Evt, Role = #role{m_drama = MDrama = #m_drama{do_list = DoL, play_list = PlayL}}, Id) ->
    case lists:keyfind(Id, #drama.id, DoL) of
        #drama{act_idx = ActIdx} when ActIdx > 0 -> %% 剧情进行中 不需要重新触发
            ok;
        Drama = #drama{num = Num} ->
            case drama_data:get(Id) of
                #drama_data{act_cond = ActCond, num = MaxNum} when Num < MaxNum orelse MaxNum =:= 0 ->
                    %% ?DEBUG("[~ts]剧情[Id:~w]事件[evt:~w]处理:~w", [Role#role.name, Id, Evt, Cond]),
                    case drama_cond:check(ActCond, Evt, Role) of
                        true ->
                            ?DEBUG("[~ts]【剧情】[Evt:~w][Cond:~w]===========> [Id:~w]", [Role#role.name, Evt, ActCond, Id]),
                            NewPlayL = PlayL ++ [Id],
                            NewDoL = lists:keyreplace(Id, #drama.id, DoL, Drama#drama{act_idx = 1, num = Num + 1}),
                            NewMDrama = MDrama#m_drama{play_list = NewPlayL, do_list = NewDoL},
                            NewRole = Role#role{m_drama = NewMDrama},
                            case PlayL of
                                [] ->
                                    {remove, play_next(NewRole)};
                                _ ->      % 当前已有剧情正在播放，不推送触发协议
                                    {remove, NewRole}
                            end;
                        false -> %% 条件不满足 不触发
                            %% ?DEBUG("[~ts]【剧情条件不满足 不触发】======================> [Id:~w]", [Role#role.name, Id]),
                            ok
                    end;
                #drama{} ->
                    remove;
                _ -> %% 不存在的剧情触发器
                    ?ERR("[~ts]不存在的剧情配置[Id:~w]", [Role#role.name, Id]),
                    remove
            end;
        _ -> %% 此触发器事件可能已完成 已经不在当前进行触发器列表中
            ?DEBUG("[~ts]此触发器事件可能已完成 已经不在当前进行触发器列表中[Id:~w]", [Role#role.name, Id]),
            remove
    end;
event(_Evt, _Role, _Id) ->
    ?DEBUG("[~ts]未加载完成时触发[Evt:~w]剧情[Id:~w]，不进行处理", [_Role#role.name, _Evt, _Id]),
    ok.

%% 开始播放剧情
client_play(Role = #role{m_drama = #m_drama{play_list = []}}, _DramaId, _Step) ->
    Role;
client_play(Role = #role{m_drama = #m_drama{play_list = [DramaId | _Rest], do_list = DoL, combat_list = CombatDoL}}, DramaId, Step) ->
    case drama_data:get(DramaId) of
        DramaData = #drama_data{} ->
            List = case is_combat_drama(DramaData) of
                       false -> DoL;
                       true -> CombatDoL
                   end,
            case lists:keyfind(DramaId, #drama.id, List) of
                #drama{act_idx = Step} ->
                    case DramaId of
                        10008 when Step == 1 ->
                            log:save(task, {Role, 0, DramaId, integer_to_binary(DramaId), 113, ?LS("剧情id"), ?LS("触发开场介绍")});
                        _ ->
                            skip
                    end,
                    play(DramaData, Role, Step, 1, false);
                Err ->
                    %% notice:alert(Role, ?T("无法播放剧情")),
                    ?ERR("[~ts]播放剧情异常[DramaId:~w][Step:~w][Err:~w]",[Role#role.name, DramaId, Step, Err]),
                    Role
            end;
        _ ->
            ?ERR("[~ts]没有对应的剧情[DramaId:~w]配置", [Role#role.name, DramaId]),
            Role
    end;
client_play(Role = #role{m_drama = #m_drama{play_list = PlayL}}, DramaId, _Step) ->
    ?ERR("[~ts]开始播放剧情错误[DramaId:~w][PlayL:~w]", [Role#role.name, DramaId, PlayL]),
    Role.

%% @doc 播放剧情
play(#drama_data{act = ActL, bid = DramaBid}, Role, Step, _LimitStep, _IsSkip) when length(ActL) < Step orelse Step =:= 0 ->
    finish(Role, drama_data:get(DramaBid));
play(Data = #drama_data{act = ActL}, Role, Step, LimitStep, _IsSkip) ->
    Size = length(ActL),
    drama_act:reset_act_play_list(),
    PlayRole = do_play(Data, Role, Step, Size, LimitStep),
    send_to_client(Data, PlayRole, true),
    case Step + LimitStep > Size + 1 orelse Step =:= 0 of         % Size + 1 才算完成，目的是由客户端控制剧情完成
        true ->
            finish(PlayRole, Data);
        _ ->
            inc_drama_step(PlayRole, Data, Step)
    end;
play(_Data, Role, _Step, _Num, _IsSkip) ->
    Role.

do_play(Data = #drama_data{act = ActL}, Role, Step, Size, Num) when Size >= Step andalso Num > 0 andalso Step > 0 ->
    Act = lists:nth(Step, ActL),
    NRole = drama_act:do(Act, Role),
    do_play(Data, NRole, Step + 1, Size, Num - 1);
do_play(_Data, Role, _Step, _Size, _Num) ->
    Role.

%% @doc 设置触发器监听事件
-spec set_trigger(DramaId :: pos_integer() | #drama_data{} | [#drama{}], #role{}) -> #role{}.
set_trigger([], Role) -> Role;
set_trigger([#drama{id = Id} | T], Role) ->
    NRole = set_trigger(Id, Role),
    set_trigger(T, NRole);
set_trigger(#drama_data{bid = Bid, event = undefined}, Role) ->
    ?ERR("[~ts]未定义剧情[Id:~w]触发条件", [Role#role.name, Bid]),
    Role;
set_trigger(#drama_data{bid = Id, event = Label}, Role) ->
    Tri = #trigger{label = Label, m = ?MODULE, f = event, a = [Id]},
    {_, NewRole} = role_trigger:add(Tri, Role),
    NewRole;
set_trigger(Id, Role) ->
    case drama_data:get(Id) of
        Data = #drama_data{} ->
            case is_combat_drama(Data) of
                false ->
                    set_trigger(Data, Role);
                true ->
                    Role
            end;
        _ -> Role
    end.

%% @doc 登录重置剧情
reset(Role) ->
    Role1 = reset_doing(Role),
    Role2 = reset_combat(Role1),
    Role3 = reset_open(Role2),
    Role4 = reset_play(Role3),
    Role5 = drama_quest:login(Role4),
    NRole = Role5,
    reset_status(NRole).

%% @doc 检查正在进行的剧情
reset_doing(Role = #role{m_drama = #m_drama{do_list = DoL}}) ->
    do_reset_doing(DoL, Role).

do_reset_doing([], Role) -> Role;
do_reset_doing([Drama = #drama{id = Id, num = _Num, act_idx = ActIdx} | T], Role = #role{m_drama = MDrama = #m_drama{play_list = [Id | PlayList], finished = _FinL, do_list = DoL}})
    when ActIdx > 0 -> %% 进行中
    case drama_data:get(Id) of
        #drama_data{offline = OffLine, act = _Acts, num = _MaxNum} ->
            if
                OffLine =:= ?drama_offline_back -> %% 上线后回到剧情头部
                    NewDoL = lists:keystore(Id, #drama.id, DoL, Drama#drama{act_idx = 1}),
                    NRole = Role#role{m_drama = MDrama#m_drama{do_list = NewDoL}},
                    do_reset_doing(T, NRole);
                true ->
                    do_reset_doing(T, Role)
            end;
        _ ->
            do_reset_doing(T, Role#role{m_drama = MDrama#m_drama{do_list = lists:keydelete(Id, #drama.id, DoL), play_list = PlayList}})
    end;
do_reset_doing([#drama{id = Id} | T], Role = #role{m_drama = MDrama = #m_drama{do_list = DoL, play_list = PlayList}}) ->
    case drama_data:get(Id) of
        #drama_data{is_open = ?true} ->
            do_reset_doing(T, Role);
        _ ->
            do_reset_doing(T, Role#role{m_drama = MDrama#m_drama{do_list = lists:keydelete(Id, #drama.id, DoL), play_list = lists:delete(Id, PlayList)}})
    end.

%% 检查战斗正在进行的剧情
reset_combat(Role = #role{m_drama = #m_drama{combat_list = DoL}}) ->
    do_reset_combat(DoL, Role).
do_reset_combat([], Role = #role{m_drama = MDrama = #m_drama{combat_list = CombatDoL, play_list = PlayL}}) ->
    DramaIds = [DramaId || #drama{id = DramaId} <- CombatDoL],
    NewPlayL = PlayL -- DramaIds,
    ?DEBUG("[~ts] ====> 检查战斗正在进行的剧情[CombatDoL:~w][PlayL:~w]", [Role#role.name, CombatDoL, PlayL]),
    NewMDrama = MDrama#m_drama{play_list = NewPlayL},
    Role#role{m_drama = NewMDrama};
do_reset_combat([Drama = #drama{id = Id, act_idx = ActIdx, num = Num} | T], Role = #role{m_drama = MDrama = #m_drama{combat_list = CombatDoL, play_list = PlayL, finished = Finished}}) ->
    case drama_data:get(Id) of
        #drama_data{is_open = ?true, offline = ?drama_offline_back, num = MaxNum} when ActIdx > 0 andalso MaxNum > Num ->
            NewCombatDoL = lists:keyreplace(Id, #drama.id, CombatDoL, Drama#drama{act_idx = 0}),
            NewPlayL = lists:delete(Id, PlayL),
            NewMDrama = MDrama#m_drama{combat_list = NewCombatDoL, play_list = NewPlayL},
            do_reset_combat(T, Role#role{m_drama = NewMDrama});
        #drama_data{is_open = ?true} when ActIdx > 0 ->
            NewCombatDoL = lists:keydelete(Id, #drama.id, CombatDoL),
            NewPlayL = lists:delete(Id, PlayL),
            NewMDrama = MDrama#m_drama{combat_list = NewCombatDoL, play_list = NewPlayL, finished = [Id | lists:delete(Id, Finished)]},
            do_reset_combat(T, Role#role{m_drama = NewMDrama});
        #drama_data{is_open = ?true} ->
            NewPlayL = lists:delete(Id, PlayL),
            NewMDrama = MDrama#m_drama{play_list = NewPlayL},
            do_reset_combat(T, Role#role{m_drama = NewMDrama});
        _ ->
            NewCombatDoL = lists:keydelete(Id, #drama.id, CombatDoL),
            NewPlayL = lists:delete(Id, PlayL),
            NewMDrama = MDrama#m_drama{play_list = NewPlayL, combat_list = NewCombatDoL},
            do_reset_combat(T, Role#role{m_drama = NewMDrama})
    end.

%% 检查正在播放的剧情
reset_play(Role = #role{m_drama = MDrama = #m_drama{play_list = PlayL, do_list = DoL}}) ->
    NowL = [Id || #drama{id = Id, act_idx = ActIdx} <- DoL, ActIdx > 0],
    PlayL0 = [Id || Id <- PlayL, lists:member(Id, NowL)], %% 删除已过期的
    NewPlayL = PlayL0 ++ (NowL -- PlayL),
    ?DEBUG("[~ts]重置正在播放的剧情===========[Play:~w]", [Role#role.name, NewPlayL]),
    Role#role{m_drama = MDrama#m_drama{play_list = NewPlayL}}.

%% 检查是否存在新默认开启的触发器
reset_open(Role) ->
    OpenIds = drama_data:open_list(),
    do_reset_open(OpenIds, Role).
do_reset_open([], Role) ->
    Role;
do_reset_open([Id | T], Role = #role{lev = Lev}) ->
    case drama_data:get(Id) of
        Data = #drama_data{lev = NeedLev} when Lev >= NeedLev ->
            case add(Role, Data) of
                {ok, NRole} ->
                    do_reset_open(T, NRole);
                _ ->
                    do_reset_open(T, Role)
            end;
        _ ->
            do_reset_open(T, Role)
    end.

%% 修正角色状态
-spec reset_status(#role{}) -> #role{}.
reset_status(Role = #role{status = ?status_normal, m_drama = #m_drama{play_list = [_ | _]}}) ->
    Role#role{status = ?status_drama};
reset_status(Role = #role{status = ?status_drama, m_drama = #m_drama{play_list = []}}) ->
    Role#role{status = ?status_normal};
reset_status(Role) ->
    Role.

%% @doc 增加一个剧情和触发器
add_drama(Role, Data) ->
    case add(Role, Data) of
        {ok, AddRole} ->
            set_trigger(Data, AddRole);
        _ ->
            Role
    end.

%% @doc 增加一个剧情
-spec add(#role{}, pos_integer() | #drama_data{}) -> {ok, #role{}}.
add(Role = #role{m_drama = MDrama = #m_drama{finished = FinL, combat_list = CombatDoL, do_list = DoL}}, Data = #drama_data{bid = Id}) ->
    case lists:member(Id, FinL) of
        false ->
            case is_combat_drama(Data) of
                false ->
                    case lists:keyfind(Id, #drama.id, DoL) of
                        false -> %% 新增加默认开启触发器
                            %% ?DEBUG("[~ts] ====> 检查战斗正在进行的剧情:~w", [Role#role.name, Id]),
                            NewDoL = [#drama{id = Id} | DoL],
                            NewMDrama = MDrama#m_drama{do_list = NewDoL},
                            {ok, Role#role{m_drama = NewMDrama}};
                        _ ->
                            %% ?DEBUG("[~ts] ====> 检查战斗正在进行的剧情:~w", [Role#role.name, Id]),
                            false
                    end;
                true ->
                    case lists:keyfind(Id, #drama.id, CombatDoL) of
                        false -> %% 新增加默认开启触发器
                            %% ?DEBUG("[~ts] ====> 检查战斗正在进行的剧情:~w", [Role#role.name, Id]),
                            NewCombatDoL =  [#drama{id = Id} | CombatDoL],
                            NewMDrama = MDrama#m_drama{combat_list = NewCombatDoL},
                            {ok, Role#role{m_drama = NewMDrama}};
                        _ ->
                            %% ?DEBUG("[~ts] ====> 检查战斗正在进行的剧情:~w", [Role#role.name, Id]),
                            false
                    end
            end;
        _ ->
            false
    end.

%% @doc 获取剧情单位
-spec get_obj(#role{}, Type::pos_integer(), Bid::pos_integer()) -> {ok, #drama_obj{}} | {error, bitstring()}.
get_obj(#role{m_drama = #m_drama{obj_list = ObjList}}, _Type, BaseId) ->
    case lists:keyfind(BaseId, #drama_obj.base_id, ObjList) of
        Obj = #drama_obj{} -> {ok, Obj};
        _ -> {error, ?T("单位不存在")}
    end.

%% @doc 添加战斗播放剧情
append_play(_Role, []) -> ok;
append_play(Role = #role{m_drama = #m_drama{play_list = PlayL}}, DramaIds) ->
    case do_append_play(Role, DramaIds) of
        {ok, NewRole = #role{m_drama = #m_drama{play_list = [DramaId | _]}}} ->
            case drama_data:get(DramaId) of
                Data = #drama_data{act = [{play_guide, _}]} ->
                    NRole = finish(NewRole, Data),
                    {ok, NRole};
                _ ->
                    case PlayL of
                        [] ->
                            trigger_send(NewRole, DramaId);
                        _  -> skip
                    end,
                    {ok, NewRole}
            end;
        _ ->
            ?ERR("[~ts]无法添加战斗播放剧情:~w", [Role#role.name, DramaIds]),
            ok
    end.

do_append_play(Role, []) ->
    {ok, Role};
do_append_play(Role = #role{m_drama = MDrama = #m_drama{play_list = PlayL, combat_list = CombatDoL}}, [DramaId | Rest]) ->
    case lists:keyfind(DramaId, #drama.id, CombatDoL) of
        Drama = #drama{num = Num, act_idx = 0} ->
            case drama_data:get(DramaId) of
                #drama_data{num = _MaxNum} ->
                    NewCombatDoL = lists:keyreplace(DramaId, #drama.id, CombatDoL, Drama#drama{act_idx = 1, num = Num + 1}),
                    NewMDrama = MDrama#m_drama{play_list = PlayL ++ [DramaId], combat_list = NewCombatDoL},
                    NewRole = Role#role{m_drama = NewMDrama},
                    do_append_play(NewRole, Rest);
                %% #drama_data{} ->
                %%     ?DEBUG("[~ts]战斗播放剧情触发次数已用完:~w", [Role#role.name, DramaId]),
                %%     do_append_play(Role, Rest);
                _ ->
                    ?ERR("[~ts]无法找到战斗播放剧情的配置:~w", [Role#role.name, DramaId]),
                    ok
            end;
        Data = #drama{} ->
            ?ERR("[~ts]触发已播放的战斗剧情:~w", [Role#role.name, Data]),
            ok;
        _ ->
            ?ERR("[~ts]无法添加战斗播放剧情:~w", [Role#role.name, DramaId]),
            ok
    end.

%% @doc 触发剧情协议发送
trigger_send(Role = #role{is_ready = ?true}, DramaId) ->
    case DramaId == drama_data:get_const(delay_drama_id) of
        true ->
            ?DEBUG("[~ts]触发剧情协议1秒后发送[Id:~w]", [Role#role.name, DramaId]),
            erlang:send_after(1500, self(), {apply_async, {?MODULE, trigger_send2, [DramaId]}}),
            ok;
        _ ->
            ?DEBUG("[~ts]触发剧情协议发送[Id:~w]", [Role#role.name, DramaId]),
            role:pack_send(proxy, Role#role.pid, 11101, {DramaId})
    end;
trigger_send(_Role, _DramaId) ->
    ok.
trigger_send2(Role, DramaId) ->
    ?DEBUG("[~ts]触发剧情协议发送[Id:~w]", [Role#role.name, DramaId]),
    role:pack_send(proxy, Role#role.pid, 11101, {DramaId}),
    {ok, Role}.

%% @doc 增加剧情当前播放步数
inc_drama_step(Role = #role{m_drama = MDrama = #m_drama{do_list = DoL, combat_list = CombatDoL}}, Data = #drama_data{bid = DramaBid}, Step) ->
    case is_combat_drama(Data) of
        false ->
            case lists:keyfind(DramaBid, #drama.id, DoL) of
                Drama = #drama{} ->
                    NewDrama = Drama#drama{act_idx = Step + 1},
                    NewDoL = lists:keyreplace(DramaBid, #drama.id, DoL, NewDrama),
                    Role#role{m_drama = MDrama#m_drama{do_list = NewDoL}};
                _ ->
                    Role
            end;
        true ->
            case lists:keyfind(DramaBid, #drama.id, CombatDoL) of
                Drama = #drama{} ->
                    NewDrama = Drama#drama{act_idx = Step + 1},
                    NewCombatDoL = lists:keyreplace(DramaBid, #drama.id, CombatDoL, NewDrama),
                    Role#role{m_drama = MDrama#m_drama{combat_list = NewCombatDoL}};
                _ ->
                    Role
            end
    end.

%% @doc 完成剧情播放
finish(
    Role = #role{m_drama = MDrama = #m_drama{play_list = PlayL, finished = FinL, do_list = DoL, combat_list = CombatDoL}},
    Data = #drama_data{bid = DramaId, act = Acts}
   )->
    NewFinL = [DramaId | lists:delete(DramaId, FinL)],
    NewPlayL = lists:delete(DramaId, PlayL),
    Role1 = 
    case is_combat_drama(Data) of
        false ->
            NewDoL = redo(Data, DoL),
            add_guide(Role#role{m_drama = MDrama#m_drama{finished = NewFinL, play_list = NewPlayL, do_list = NewDoL}}, lists:reverse(Acts));
        true ->
            NewCombatDoL = redo(Data, CombatDoL),
            combat_drama:drama_finish(Role, DramaId),
            Role#role{m_drama = MDrama#m_drama{finished = NewFinL, play_list = NewPlayL, combat_list = NewCombatDoL}}
    end,
    DramaRole = Role1,
    ?DEBUG("[~ts]=========>动作执行完成~w", [Role#role.name, DramaId]),
    Evt = #evt_broadcast_drama{base_id = DramaId},
    FireRole = role_trigger:fire(Evt, DramaRole),
    case DramaId of 
        10010 -> role_lib:push_setname(FireRole);
        10008 -> log:save(task, {Role, 1, DramaId, integer_to_binary(DramaId), 113, ?LS("剧情id"), ?LS("触发开场介绍")});
        _ -> skip
    end,
    play_next(FireRole).

%% @doc 增加引导
add_guide(Role = #role{lev = Lev, m_drama = MDrama = #m_drama{guide_list = GuideList}}, [{play_guide, GuideId} | _]) ->
    case drama_cond:check_guide_tri_cond(GuideId, Role) of
        true ->
            case get(skip_guide) of 
                ?true ->
                    ?DEBUG("~ts 引导跳过[~w],直接完成", [Role#role.name, GuideId]),
                    role_trigger:fire(#evt_finish_guide{base_id = GuideId}, Role);
                _ ->
                    case GuideList of
                        [] -> ?DEBUG("~ts=========播放引导:~w", [Role#role.name, GuideId]);
                        _ -> ?ERR("~ts=========播放引导:~w GuileList:~w", [Role#role.name, GuideId, GuideList])
                    end,
                    NRole = Role#role{m_drama = MDrama#m_drama{guide_list = [{GuideId, 0, date:unixtime()}]}},
                    log:save(task, {NRole, 0, GuideId, integer_to_binary(GuideId), 99, ?LS("引导"), util:fbin("lev:~w", [Lev])}),
                    finish_guide(GuideList, NRole, util:fbin(?LS("播放下一引导:~w"), [GuideId])) 
            end;
        _Err ->
            ?ERR("~ts 引导[~w]触发条件不足,直接完成:~w", [Role#role.name, GuideId, _Err]),
            role_trigger:fire(#evt_finish_guide{base_id = GuideId}, Role)
    end;
add_guide(Role, _) ->
    Role.

%% 播放下一剧情
play_next(Role = #role{m_drama = #m_drama{play_list = [NextId | _T]}}) ->
    case drama_data:get(NextId) of 
        Data = #drama_data{act = []} ->
            finish(Role, Data);
        Data = #drama_data{act = [{play_guide, _GuideId}]} ->
            finish(Role, Data);
        _Data ->
            trigger_send(Role, NextId),
            Role 
    end;
play_next(Role = #role{m_drama = #m_drama{guide_list = [{GuideId, N, _Time} | _]}}) ->
    ?DEBUG("~ts 通知客户端播放引导:~w n:~w", [Role#role.name, GuideId, N]),
    sys_conn:pack_send(11120, {GuideId, N}),
    Role;
play_next(Role) ->
    reset_status(Role).

%% @doc 检查重新进入监听列表
redo(#drama_data{bid = DramaId, num = MaxNum}, DoL) ->
    case lists:keyfind(DramaId, #drama.id, DoL) of
        Drama = #drama{num = Num} when Num < MaxNum andalso MaxNum > 1 ->
            NewDrama = Drama#drama{act_idx = 0},
           lists:keyreplace(DramaId, #drama.id, DoL, NewDrama);
        #drama{} ->
           lists:keydelete(DramaId, #drama.id, DoL);
        _ -> DoL
    end.

%% 推送本次播报剧情
send_to_client(#drama_data{bid = Id}, Role, true) ->
    case drama_act:get_act_play_list() of
        [] ->
            skip;
        L ->
            ?DEBUG("[~ts] 推送本次播报剧情", [Role#role.name]),
            role:pack_send(Role, 11110, {Id, L})
    end;
send_to_client(_Data, _Role, _IsPush) ->
    skip.

%% @doc 是否是战斗剧情
is_combat_drama(#drama_data{event = Label}) ->
    Label =:= ?drama_combat_label;
is_combat_drama(DramaId) ->
    case drama_data:get(DramaId) of
        Data = #drama_data{} ->
            is_combat_drama(Data);
        _ -> false
    end.

%% @doc 完成引导
finish_guide([], Role, _Reason) -> Role;
finish_guide([Guide | T], Role, Reason) ->
    GuideId = element(1, Guide),
    NRole = role_trigger:fire(#evt_finish_guide{base_id = GuideId}, Role),
    log:save(task, {NRole, 1, GuideId, integer_to_binary(GuideId), 99, ?LS("引导")}),
    finish_guide(T, NRole, Reason).
