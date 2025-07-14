%%----------------------------------------------------
%% 元宵冒险活动
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_lanterm_adventure1).
-export([
    init/0
    ,login/1
    ,info/1
    ,zero_flush/1
    ,finish/2
    ,push_quest_info/1
    ,role_group_revise/0
    ,fix_quest/0
    ,fix_quest/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("holiday_lanterm.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("trigger.hrl").
-include("quest.hrl").
-include("var.hrl").

%% @doc 初始化
-spec init() -> #m_lanterm_adventure1{}.
init() -> #m_lanterm_adventure1{}.

role_group_revise() ->
    role_group:apply(world, {?MODULE, login, []}),
    ok.

%% @doc 登录处理 (判断活动开启，清除旧数据, 匹配新数据)
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    Role1 = do_ref_quest(Role),
    {ok, NewRole} = fix_quest(Role1),
    holiday:push_bid_can_reward(NewRole, ?hd_93031_func_lantern_adventure),
    {ok, NewRole}.

%% @doc 0点处理 (判断任务重置,重新计算任务结算时间)
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role) ->
    NewRole = #role{m_lanterm_adventure1 = #m_lanterm_adventure1{camp_id = CampId, quest_list = QuestList}}= do_ref_quest(Role),
    holiday:push_bid_can_reward(NewRole, ?hd_93031_func_lantern_adventure),
    sys_conn:pack_send(24813, {QuestList, CampId}),
    {ok, NewRole}.

fix_quest() ->
    role_group:apply(world, {?MODULE, fix_quest, []}),
    ok.
fix_quest(Role = #role{m_lanterm_adventure1 = MLantermAdventure1 = #m_lanterm_adventure1{quest_list = QuestList}}) ->
    Now = date:unixtime(),
    case Now < 1572537600 of
        true ->
            QuestId = 3613,
            case lists:keyfind(QuestId, #quest.id, QuestList) of
                Q = #quest{finish = ?false, progress = Progress} ->
                    case var:get_var(Role, day, ?var_day_day_guild_donate, []) of
                        [] ->
                            {ok, Role};
                        _ -> %% 已捐赠过
                            NewProgress = [P#quest_progress{finish = ?true, value = 1}  || P <- Progress],
                            NewQ = Q#quest{finish = ?true, progress = NewProgress},
                            NewQuestList = lists:keystore(QuestId, #quest.id, QuestList, NewQ),
                            Role1 = del_quest([Q], Role),
                            NRole = Role1#role{m_lanterm_adventure1 = MLantermAdventure1#m_lanterm_adventure1{quest_list = NewQuestList}},
                            {ok, NRole}
                    end;
                _ ->
                    {ok, Role}
            end;
        _ ->
            {ok, Role}
    end.

%% @doc 请求任务进度
-spec info(#role{}) -> {ok, #role{}} | ok.
info(Role = #role{name = Name, id = Id, m_lanterm_adventure1 = #m_lanterm_adventure1{camp_id = CampId, quest_list = QuestList}}) ->
    case holiday_lib:get_open_holiday([?hd_93031_func_lantern_adventure]) of
        #holiday{camp_id = CampId} ->
            sys_conn:pack_send(24813, {QuestList, CampId}),
            ok;
        #holiday{camp_id = CampIdT} ->
            ?ERR("[~ts]玩家id:~w 元宵冒险活动流程有误，执行重载任务进度", [Name, Id]),
            NewRole = #role{m_lanterm_adventure1 = #m_lanterm_adventure1{quest_list = NewQuestList}} = do_ref_quest(Role),
%%            sys_conn:pack_send(24813, {NewQuestList}),
            {ok, NewRole, NewQuestList, CampIdT};
        _ ->
            notice:alert(?T("活动已结束")),
            ok
    end.

%% @doc 任务领取
-spec finish(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
finish(Role = #role{m_lanterm_adventure1 = #m_lanterm_adventure1{camp_id = CampId, quest_list = QuestList}}, Id) ->
    case holiday_lib:get_open_holiday(Role, [?hd_93031_func_lantern_adventure]) of
        #holiday{title = Name, camp_id = CampId} ->
            case lists:keyfind(Id, #quest.id, QuestList) of
                Q = #quest{finish = ?true} ->
                    #holiday_lanterm_adventure_data{award = Award} = holiday_lanterm_adventure_data:get(Id),
                    Gain = format:val_to_gain(Award, holiday_lanterm_adventure1),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole = #role{m_lanterm_adventure1 = MLanterm = #m_lanterm_adventure1{quest_list = NQuestList}}} ->
                            log:log_gain(Gain, Role, NRole, util:fbin(?T("运营活动_~ts"), [Name]), util:fbin("冒险奖励领取 ~w", [{CampId, Id}])),
                            NewQuestList = lists:keystore(Id, #quest.id, NQuestList, Q#quest{finish = 2}),
                            NewRole = NRole#role{m_lanterm_adventure1 = MLanterm#m_lanterm_adventure1{quest_list = NewQuestList}},
                            holiday:push_bid_can_reward(NewRole, ?hd_93031_func_lantern_adventure),
                            holiday:push_bid_can_reward(NewRole, ?hd_93037_func_petard),    %%  花火活动道具红点判断
                            {ok, NewRole};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end;
                #quest{finish = ?false} ->
                    {false, ?T("任务未完成")};
                #quest{} ->
                    {false, ?T("奖励已领取")};
                _ ->
                    {false, ?T("参数错误")}
            end;
        _ ->
            {false, ?T("活动已结束")}
    end.

%% @doc 推送任务进度变化
push_quest_info(NewQuest) ->
    sys_conn:pack_send(24811, {NewQuest}).

%% 判断当前可领取哪些任务,活动变化修正角色数据
do_ref_quest(Role = #role{m_lanterm_adventure1 = _OldM = #m_lanterm_adventure1{camp_id = OldCampId, quest_list = L}}) ->
    case holiday_lib:get_open_holiday([?hd_93031_func_lantern_adventure]) of
        #holiday{camp_id = CampId, end_time = HolidayEndTime} ->
            %% 活动未改变 处理任务重置 兼容新任务
            %% 1：删除过期的任务
            Now = date:unixtime(),
            L1 = [Q || Q = #quest{end_time = EndTime} <- L, EndTime > Now],
            %% 2:任务修正
            L2 = quest_revise:do_list(Role, holiday_lanterm_adventure1, L1),
            %% 3：加载新任务
            L3 = add_new(Role, CampId, L2, Now, HolidayEndTime),
            %% 4:删除全部任务触发器，先删除触发器，再重新触发
            DelQ = [T || T <- L],
            Role1 = del_quest(DelQ, Role),
            %% 5：加载任务
            {NewL, Role2 = #role{m_lanterm_adventure1 = MLanterm}} = quest:load_quest(L3, [], holiday_lanterm_adventure1, Role1),
            NewMLanterm = case OldCampId == CampId of
                true -> MLanterm#m_lanterm_adventure1{camp_id = CampId, quest_list = NewL};
                _ -> MLanterm#m_lanterm_adventure1{camp_id = CampId, quest_list = NewL, old_data = {OldCampId, L}}
            end,
            Role2#role{m_lanterm_adventure1 = NewMLanterm};
        _ ->
            Role
    end.

%% 兼容新任务处理
add_new(Role, CampId, L, Now, HolidayEndTime) ->
    QuestList = holiday_lanterm_adventure_data:get_quest_by_camp_id(CampId),
    add_new2(QuestList, L, Role, Now, [], HolidayEndTime).
add_new2([], _OldQuest, _Role, _Now, L, _HolidayEndTime) ->
    L;
add_new2([Id|Ids], OldQuest, Role, Now, L, HolidayEndTime) ->
    case lists:keyfind(Id, #quest.id, OldQuest) of
        Q = #quest{} ->
            add_new2(Ids, OldQuest, Role, Now, [Q | L], HolidayEndTime);
        _ ->
            #holiday_lanterm_adventure_data{ref_day = RefDay, progress = Progress} = holiday_lanterm_adventure_data:get(Id),
            Progress1 = quest_prog_init:do(Role, Progress, Id),
            Finish = case [false || #quest_progress{finish = ?false} <- Progress1] of
                [] -> ?true;
                _ -> ?false
            end,
            EndTime = min(Now + date:now_diff(RefDay, {0, 0, 0}), HolidayEndTime),
            NewQuest = #quest{id = Id, finish = Finish, progress = Progress1, end_time = EndTime},
            add_new2(Ids, OldQuest, Role, Now, [NewQuest | L], HolidayEndTime)
    end.

%% @doc 删除任务触发器
-spec del_quest([#quest{}], #role{}) -> #role{}.
del_quest([], Role) -> Role;
del_quest([#quest{progress = Progress}|Other], Role) ->
    Tids = [Tid || #quest_progress{finish = ?false, trigger = Tid} <- Progress, is_tuple(Tid)],
    NewRole = role_trigger:del(Tids, Role),
    del_quest(Other, NewRole).
