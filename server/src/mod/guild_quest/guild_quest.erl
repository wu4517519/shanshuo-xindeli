%%----------------------------------------------------
%% 公会活动任务处理
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild_quest).
-export([
    init/0
    ,gm/2
    ,login/1
    ,reload/1
    ,five_flush/2
    ,push_base/1
    ,push_list/1
    ,push_quest/2
    ,join_guild/1
    ,commit/2
    ,update/3
    ,uplev/1
    ,calc_attr/1
]).
-include("common.hrl").
-include("role.hrl").
-include("guild_quest.hrl").
-include("quest.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("guild.hrl").
-include("attr.hrl").
-include("trigger.hrl").

%% @doc 初始化处理
-spec init() -> #m_guild_quest{}.
init() -> #m_guild_quest{}.

%% @doc GM命令处理
-spec gm(#role{}, tuple()) -> {ok, #role{}}.
gm(Role = #role{m_guild_quest = MGuildQuest = #m_guild_quest{exp = Exp}, guild_bag = #guild_bag{pid = GuildPid}}, {add_exp, AddExp}) ->
    NRole = Role#role{m_guild_quest = MGuildQuest#m_guild_quest{exp = Exp + AddExp}},
    guild:info(GuildPid, {add_vitality, AddExp}),
    push_base(NRole),
    {ok, NRole}.

%% @doc 登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{m_guild_quest = #m_guild_quest{list = List}}) ->
    List1 = quest_revise:do_list(Role, guild_quest, List),
    {NewList, Role1 = #role{m_guild_quest = MGuildQuest}} = quest:load_quest(List1, [], guild_quest, Role),
    NRole = Role1#role{m_guild_quest = MGuildQuest#m_guild_quest{list = NewList}},
    {ok, check_new_quest(NRole)}.

reload(all) ->
    role_group:apply(world, {?MODULE, reload, []});
reload(Role) ->
    {ok, check_new_quest(Role)}.

%% @doc 5点更新
-spec five_flush(#role{}, boolean()) -> ok | {ok, #role{}}.
five_flush(Role = #role{m_guild_quest = MGuildQuest = #m_guild_quest{list = List}}, SameWeek) ->
    Role0 = case SameWeek of 
        false -> Role#role{m_guild_quest = MGuildQuest#m_guild_quest{day_exp = 0, week_exp = 0}};
        true -> Role#role{m_guild_quest = MGuildQuest#m_guild_quest{day_exp = 0}}
    end,
    Role1 = do_clean(List, Role0, SameWeek, []),
    NRole = check_new_quest(Role1),
    {ok, NRole}.

%% @doc 基本信息处理
-spec push_base(#role{}) -> ok.
push_base(#role{m_guild_quest = #m_guild_quest{lev = Lev, exp = Exp, day_exp = DayExp, week_exp = WeekExp}}) ->
    sys_conn:pack_send(16900, {Lev, Exp, DayExp, WeekExp}),
    ok.

%% @doc 任务信息处理
-spec push_list(#role{}) -> ok.
push_list(#role{m_guild_quest = #m_guild_quest{list = List}}) ->
    CliList = [to_cli(I) || I <- List],
    sys_conn:pack_send(16901, {CliList}),
    ok.

%% @doc 推送任务信息
-spec push_quest(#role{}, list()) -> ok.
push_quest(_Role, List) ->
    CliList = [to_cli(I) || I <- List],
    sys_conn:pack_send(16902, {CliList}),
    ok.
to_cli(#quest{id = Id, finish = Finish, progress = [#quest_progress{target_val = TarVal, value = Val}]}) ->
    {Id, Finish, TarVal, Val};
to_cli(#quest{id = Id, finish = Finish, progress = []}) ->
    {Id, Finish, 1, 1}.

%% @doc 属性计算
-spec calc_attr(#role{}) -> #attr{}.
calc_attr(#role{guild_bag = #guild_bag{id = Id, lev = GLev}, m_guild_quest = #m_guild_quest{lev = Lev}}) when Id =/= ?guild_null_id ->
    case GLev >= guild_quest_data:get_const(open_glev) of
        true ->
            case guild_quest_data:get_lev(Lev) of 
                #guild_quest_lev_data{attr = AttrL} ->
                    AttrL;
                _ ->
                    []
            end;
        _ ->
            []
    end;
calc_attr(_R) ->
    [].

%% @doc 加入联盟处理
-spec join_guild(#role{}) -> #role{}.
join_guild(Role) ->
    check_new_quest(Role).

%% @doc 任务条件更新
-spec update(#role{}, #quest{}, #quest_progress{}) -> #role{}.
update(Role = #role{m_guild_quest = MGuildQuest = #m_guild_quest{list = Quests, exp = Exp, day_exp = DayExp, week_exp = WeekExp}, guild_bag = #guild_bag{pid = GuildPid}}, Q = #quest{id = QuestId, progress = [#quest_progress{value = Val1}]}, P = #quest_progress{value = NewVal}) when NewVal > Val1 ->
    NewP = [P],
    #guild_quest_data{exp = AddExp} = guild_quest_data:get(QuestId),
    notice:alert(util:fbin(?T("公会活跃值+~w"), [AddExp])),
    NRole = 
    case [false || #quest_progress{finish = ?false} <- NewP] of
        [] -> %% 所有进度完成 本成就可提交
            NewQuest = Q#quest{progress = NewP, finish = ?quest_status_reward},
            push_quest(Role, [NewQuest]),
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            guild:info(GuildPid, {add_vitality, AddExp}),
            Role#role{m_guild_quest = MGuildQuest#m_guild_quest{list = NewQuests, exp = Exp + AddExp, day_exp = DayExp + AddExp, week_exp = WeekExp + AddExp}};
        _ -> %% 有进度没完成 还不能提交
            NewQuest = Q#quest{progress = NewP},
            push_quest(Role, [NewQuest]),
            NewQuests = lists:keyreplace(QuestId, #quest.id, Quests, NewQuest),
            guild:info(GuildPid, {add_vitality, AddExp}),
            Role#role{m_guild_quest = MGuildQuest#m_guild_quest{list = NewQuests, exp = Exp + AddExp, day_exp = DayExp + AddExp, week_exp = WeekExp + AddExp}}
    end,
    push_base(NRole),
    NRole;
update(Role, _Q, _P) ->
    ?ERR("角色[~ts]增加任务进度时异常:~w", [Role#role.name, _P]),
    Role.

%% @doc 提交任务处理
-spec commit(#role{}, pos_integer()) -> {false, binary()} | {ok, #role{}}.
commit(Role = #role{m_guild_quest = MGuildQuest = #m_guild_quest{list = List, exp = Exp, day_exp = DayExp, week_exp = WeekExp}, guild_bag = #guild_bag{pid = GuildPid}}, Id) ->
    case guild_quest_data:get(Id) of 
        #guild_quest_data{exp = AddExp} ->
            case lists:keyfind(Id, #quest.id, List) of 
                false ->
                    {false, ?T("任务数据不存在")};
                #quest{finish = ?quest_status_reward} ->
                    {false, ?T("已提交")};
                Q = #quest{finish = ?quest_status_true} ->
                    NewQ = Q#quest{finish = ?quest_status_reward},
                    NewList = lists:keyreplace(Id, #quest.id, List, NewQ),
                    NRole = Role#role{m_guild_quest = MGuildQuest#m_guild_quest{list = NewList, exp = Exp + AddExp, day_exp = DayExp + AddExp, week_exp = WeekExp + AddExp}},
                    guild:info(GuildPid, {add_vitality, AddExp}),
                    notice:alert(util:fbin(?T("公会活跃值+~w"), [AddExp])),
                    push_quest(NRole, [NewQ]),
                    push_base(NRole),
                    {ok, NRole};
                _ ->
                    {false, ?T("任务未完成")}
            end;
        _ ->
            {false, ?T("任务数据不存在")}
    end.

%% @doc 升级处理
-spec uplev(#role{}) -> {false, binary()} | {ok, #role{}}.
uplev(Role = #role{m_guild_quest = MGuildQuest = #m_guild_quest{exp = Exp, lev = Lev}}) ->
    case guild_quest_data:get_lev(Lev) of
        #guild_quest_lev_data{exp = NeedExp} when Exp >= NeedExp ->
            case guild_quest_data:get_lev(Lev + 1) of
                #guild_quest_lev_data{items = Items} ->
                    GL = format:val_to_gain(Items, guild_quest),
                    case role_gain:do_notice(Role, GL) of 
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            Role2 = Role1#role{m_guild_quest = MGuildQuest#m_guild_quest{lev = Lev + 1, exp = Exp - NeedExp}},
                            Role3 = partner_lib:ref_partner_by_type(Role2, [0], []),
                            NRole = role_trigger:fire(#evt_guild_quest_lev{lev = Lev + 1}, Role3),
                            push_base(NRole),
                            log:log_gain(GL, Role, NRole, ?log_guild_quest, util:fbin("lev:~w", [Lev])),
                            guild_member:update(NRole, sync),
                            {ok, NRole} 
                    end;
                _ ->
                    {false, ?T("当前已满级")}
            end;
        #guild_quest_lev_data{} ->
            {false, ?T("活跃值不足")};
        _ ->
            {false, ?T("等级数据不存在")}
    end.

%% @doc 任务清理处理
do_clean([], Role = #role{m_guild_quest = MGuildQuest}, _SameWeek, List) ->
    Role#role{m_guild_quest = MGuildQuest#m_guild_quest{list = List}};
do_clean([Q = #quest{id = Id, progress = Progress} | T], Role, SameWeek, List) ->
    case guild_quest_data:get(Id) of
        #guild_quest_data{type = 2} when SameWeek =:= true ->
            do_clean(T, Role, SameWeek, [Q | List]);
        _ ->
            Tids = [Tid || #quest_progress{trigger = Tid, finish = ?false} <- Progress, is_tuple(Tid)],
            NRole = role_trigger:del(Tids, Role),
            do_clean(T, NRole, SameWeek, List)
    end.

%% @doc 新任务检查处理
check_new_quest(Role = #role{guild_bag = #guild_bag{id = {0, _}}}) ->
    Role;
check_new_quest(Role) ->
    do_check_new_quest(guild_quest_data:list(), Role).
do_check_new_quest([], Role) ->
    Role;
do_check_new_quest([Id | T], Role = #role{m_guild_quest = MGuildQuest = #m_guild_quest{list = List}}) ->
    case lists:keymember(Id, #quest.id, List) of 
        true ->
            do_check_new_quest(T, Role);
        _ ->
            #guild_quest_data{progress = Progress} = guild_quest_data:get(Id),
            Progress1 = quest_prog_init:do(Role, Progress, Id),
            Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
                         [] -> ?true;
                         _ -> ?false
                     end,
            {NewProgress, Role1} = quest:load_progress(Progress1, guild_quest, Id, [], Role),
            NewQuest = #quest{id = Id, finish = Finish, progress = NewProgress},
            NewList = [NewQuest | List],
            NRole = Role1#role{m_guild_quest = MGuildQuest#m_guild_quest{list = NewList}},
            do_check_new_quest(T, NRole) 
    end.

