%%----------------------------------------------------
%% 个人空间-成长之路数据
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(room_grow).
-export([
    gm_set_log/2
    ,gm_init/1
    ,login/1
    ,init/0
    ,get_info/3
    ,update/3
    ,do_finish/3
    ,get_carnival_data/1
]).
-include("common.hrl").
-include("role.hrl").
-include("role_room.hrl").
-include("quest.hrl").
-include("rank.hrl").

%% 制造日志数据
gm_set_log(Role, Id) ->
    NRole1 = #role{m_room_grow = M = #m_room_grow{finish = Finishs, doing = Quests}} = to_log_info(Role, Id, #{}),
    FinishIds = calc_finish_ids(Id),
    NFinishs = FinishIds ++ Finishs,
    NQuests = [T || T = #quest{id = IdT} <- Quests, not lists:member(IdT, NFinishs)],
    DelQuest = Quests -- NQuests,
    NRole2 = del_quest(DelQuest, NRole1),
    {ok, NRole2#role{m_room_grow = M#m_room_grow{finish = NFinishs, doing = NQuests}}}.

gm_init(Role) ->
    {ok, Role#role{m_room_grow = #m_room_grow{}}}.

%% @doc 初始化
-spec init() -> #m_room_grow{}.
init() -> #m_room_grow{}.

%% @doc 登录处理 (判断活动开启，清除旧数据, 匹配新数据)
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    NewRole = do_ref_quest(Role),
    {ok, NewRole}.

%% @doc 查看成长之路信息
-spec get_info(#role{}, pos_integer(), pos_integer()) -> [].
get_info(#role{m_room_grow = #m_room_grow{info = Info}}, Start0, Num) ->
    Len = length(Info),
    Start = util:check_range(Start0, 1, max(1,Len)),
    NInfo = util:if_true(Start0 == 0, Info, lists:reverse(Info)),  %% 如果开始是0，则倒叙取
    PushList = lists:sublist(NInfo, Start, Num),
    sys_conn:pack_send(25830, {Start0, Num, Len, PushList}).

%% @doc 查看成长之路信息
-spec get_carnival_data(#role{}) -> [].
get_carnival_data(#role{m_room_grow = #m_room_grow{info = Info}}) ->
    Ids = lists:reverse(lists:sort(room_grow_data:get_carnival_ids())),
    case get_carnival_data(Ids, Info) of
        {ok, Id, Name} ->
            sys_conn:pack_send(25833, {Id, Name});
        _ ->
            sys_conn:pack_send(25833, {0, <<>>})
    end.
get_carnival_data([], _Info) -> false;
get_carnival_data([Id | Ids], Info) ->
    case lists:keyfind(Id, #room_grow.id, Info) of
        #room_grow{arge = Arges} ->
            case lists:keyfind(1, 1, Arges) of
                {_, Name} -> {ok, Id, Name};
                _ -> get_carnival_data(Ids, Info)
            end;
        _ ->
            get_carnival_data(Ids, Info)
    end.

%% @doc 任务条件更新
-spec update(#role{}, #quest{}, #quest_progress{}) -> #role{}.
update(Role = #role{trigger = {_, List}, m_room_grow = M = #m_room_grow{finish = Finishs, doing = Quests}}, Q = #quest{id = QuestId}, P = #quest_progress{ext_data = ExtData}) ->
    case lists:member(QuestId, Finishs) of
        true -> Role;
        _ ->
            NewP = [P],
            NRole =
                case [false || #quest_progress{finish = ?false} <- NewP] of
                    [] -> %% 所有进度完成 本成就可提交
                        Cache = list_util:keyfind(cache, ExtData, #{time => date:unixtime()}),
                        do_finish(Role, QuestId, Cache);
                    _ -> %% 有进度没完成 还不能提交
                        NewQuest = Q#quest{progress = NewP},
                        NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
                        Role#role{m_room_grow = M#m_room_grow{doing = NewQuests}}
                end,
            NRole
    end;
update(Role, _Q, _P) ->
    ?ERR("角色[~ts]增加任务进度时异常:~w", [Role#role.name, _P]),
    Role.

%% @doc 任务完成时触发
-spec do_finish(#role{}, pos_integer(), map()) -> #role{}.
do_finish(Role, Id, Cache) ->
    NRole1 = #role{m_room_grow = M = #m_room_grow{finish = Finishs, doing = Quests}} = to_log_info(Role, Id, Cache),
    FinishIds = calc_finish_ids(Id),
    NFinishs = FinishIds ++ Finishs,
    NQuests = [T || T = #quest{id = IdT} <- Quests, not lists:member(IdT, NFinishs)],
    DelQuest = Quests -- NQuests,
    NRole2 = del_quest(DelQuest, NRole1),
    {NewQuests, NewFinishs, NRole3} = case room_grow_data:get_is_repeat(Id) of
                         ?true ->
                             #quest_data{progress = Progress} = room_grow_data:get(Id),
                             case room_grow_init:do(NRole2, Progress, Id) of
                                 Progress1 = [_|_] ->
                                     Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
                                                  [] -> ?true;
                                                  _ -> ?false
                                              end,
                                     NewQuest = #quest{id = Id, finish = Finish, progress = Progress1},
                                     {NewQuestT, RoleT} = quest:load_quest([NewQuest], [], room_grow, NRole2),
                                     {NewQuestT ++ NQuests, lists:delete(Id, NFinishs), RoleT};
                                 _ERR ->
                                     ?ERR("~ts的成长之路重新加载~w任务时出错~w", [Role#role.name, Id, _ERR]),
                                     {NQuests, NFinishs, NRole2}
                             end;
                         _ ->
                             {NQuests, NFinishs, NRole2}
                     end,
    NRole3#role{m_room_grow = M#m_room_grow{finish = NewFinishs, doing = NewQuests}}.

%% 一个任务完成时 计算出哪些任务不需要处理，一起完成
calc_finish_ids(Id) ->
    case room_grow_data:get_group(Id) of
        {val_not_exist, _} ->
            [Id];
        {Group, Pro} ->
            Ids = room_grow_data:get_id_by_group(Group),
            [IdT || {IdT, Pro2} <- Ids, Pro2 =< Pro];
        _ ->
            [Id]
    end.
%% 一个任务完成时 计算出记录信息
to_log_info(Role, Id, Cache) ->
    RandId = room_grow_data:get_rand_id(Id),
    case room_grow_data:get_rand_list(RandId) of
        RandList = [_|_] ->
            RecId = list_util:rand(RandList),
            to_log(Role, RandId, RecId, Cache);
        _ ->
%%            ?ERR("成长之路存在未配置记录随即库id的任务:~w", [Id]),
            Role
    end.
to_log(Role = #role{m_room_grow = M = #m_room_grow{info = List, next_id = Order}}, RandId, RecId, Cache) ->
    Atoms =
    case room_grow_data:get_vals(RandId) of
        AtomsT = [_|_] ->
            [Atom || Atom <- AtomsT, Atom =/= undefined];
        _ ->
            []
    end,
    Vals = to_log_vals(Role, Atoms, 1, Cache, []),
    Time = maps:get(time, Cache, date:unixtime()),
    Info =
    #room_grow{
        id = RecId
        ,order = Order
        ,time = Time
        ,arge = Vals
    },
    Role#role{m_room_grow = M#m_room_grow{info = [Info | List], next_id = Order + 1}}.

to_log_vals(_Role, [], _, _Cache, L) -> L;
to_log_vals(Role = #role{name = Name}, [role_name | Atoms], Pos, Cache, L) ->
    to_log_vals(Role, Atoms, Pos + 1, Cache, [{Pos, Name} | L]);
to_log_vals(Role = #role{id = RoleId}, [best_power_rank | Atoms], Pos, Cache, L) ->
    Rank = rank:idx(?rank_role_power, RoleId),
    RankStr = util:if_true(Rank == 0, ?T("999+"), integer_to_binary(Rank)),
    to_log_vals(Role, Atoms, Pos + 1, Cache, [{Pos, RankStr} | L]);
to_log_vals(Role, [Atom | Atoms], Pos, Cache, L) ->
    Val = util:to_binary(maps:get(Atom, Cache, ?T("未知"))),
    to_log_vals(Role, Atoms, Pos + 1, Cache, [{Pos, Val} | L]).

%% 判断当前可领取哪些任务,活动变化修正角色数据
do_ref_quest(Role = #role{m_room_grow = #m_room_grow{doing = DoQuests}}) ->
    %% 1:把接受的触发都删除
    Role1 = del_quest(DoQuests, Role),
    %% 2:修正任务
    DoQuests1 = quest_revise:do_list(Role1, room_grow, DoQuests),
    %% 3:计算出当前已完成的任务 (这里先计算，加载新任务后再计算一次，预防任务完成异常)
    Role2 = #role{m_room_grow = #m_room_grow{finish = Finishs1, doing = DoQuests2}} = do_check_finish(Role1, DoQuests1, []),
    %% 4:加载新任务
    {Role3, DoQuests3} = add_new(Role2, Finishs1, DoQuests2),
    %% 5：计算出当前已完成的任务
    Role4 = #role{m_room_grow = #m_room_grow{doing = DoQuests4}} = do_check_finish(Role3, DoQuests3, []),
    {NewL, Role5 = #role{m_room_grow = M}} = quest:load_quest(lists:reverse(lists:keysort(#quest.id, DoQuests4)), [], room_grow, Role4),
    NewMLanterm = M#m_room_grow{doing = NewL},
    Role5#role{m_room_grow = NewMLanterm}.

do_check_finish(Role = #role{m_room_grow = M}, [], Quests) -> Role#role{m_room_grow = M#m_room_grow{doing = Quests}};
do_check_finish(Role = #role{m_room_grow = M = #m_room_grow{finish = Finishs}}, [Q = #quest{id = Id, finish = ?true, progress = [#quest_progress{ext_data = ExtData}]} | DoQuests], Quests) ->
%%    Cache = list_util:keyfind(cache, ExtData, #{time => date:unixtime()}),
%%    NRole1 = to_log_info(Role, Id, Cache),
    NRole1 = Role,
    FinishIds = calc_finish_ids(Id),
    NFinishs = FinishIds ++ Finishs,
    NQuests = [T || T = #quest{id = IdT} <- Quests, not lists:member(IdT, NFinishs)],
    NRole = NRole1#role{m_room_grow = M#m_room_grow{finish = NFinishs}},
    do_check_finish(NRole, DoQuests, NQuests);
do_check_finish(Role = #role{m_room_grow = #m_room_grow{finish = Finishs}}, [Q = #quest{id = Id} | DoQuests], Quests) ->
    case lists:member(Id, Finishs) of
        true ->
            do_check_finish(Role, DoQuests, Quests);
        _ ->
            do_check_finish(Role, DoQuests, [Q | Quests])
    end.

%% 兼容新任务处理
add_new(Role, Finishs, DoQuests) ->
    QuestList = room_grow_data:list(),
    Now = date:unixtime(),
    add_new2(QuestList, DoQuests, Finishs, Role, Now, []).
add_new2([], _OldQuest, _Finishs, Role, _Now, L) ->
    {Role, L};
add_new2([Id|Ids], OldQuest, Finishs, Role = #role{m_room_grow = M = #m_room_grow{finish = AllFinish}}, Now, L) ->
    case lists:member(Id, Finishs) of
        true ->
            add_new2(Ids, OldQuest, Finishs, Role, Now, L);
        _ ->
            case lists:keyfind(Id, #quest.id, OldQuest) of
                Q = #quest{} ->
                    add_new2(Ids, OldQuest, Finishs, Role, Now, [Q | L]);
                _ ->
                    #quest_data{progress = Progress} = room_grow_data:get(Id),
                    case room_grow_init:do(Role, Progress, Id) of
                        Progress1 = [_|_] ->
                            Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
                                         [] -> ?true;
                                         _ -> ?false
                                     end,
                            NewQuest = #quest{id = Id, finish = Finish, progress = Progress1},
                            add_new2(Ids, OldQuest, Finishs, Role, Now, [NewQuest | L]);
                        finish ->
                            add_new2(Ids, OldQuest, Finishs, Role#role{m_room_grow = M#m_room_grow{finish = [Id | AllFinish]}}, Now, L);
                        {finish, Cache} ->
                            NRole = do_finish(Role, Id, Cache),
                            add_new2(Ids, OldQuest, Finishs, NRole, Now, L);
                        _ ->
                            add_new2(Ids, OldQuest, Finishs, Role, Now, L)
                    end
            end
    end.

%% @doc 删除任务触发器
-spec del_quest([#quest{}], #role{}) -> #role{}.
del_quest([], Role) -> Role;
del_quest([#quest{progress = Progress}|Other], Role) ->
    Tids = [Tid || #quest_progress{finish = ?false, trigger = Tid} <- Progress, is_tuple(Tid)],
    NewRole = role_trigger:del(Tids, Role),
    del_quest(Other, NewRole).