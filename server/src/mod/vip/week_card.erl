%%----------------------------------------------------
%% 周卡
%%
%% @author yzq
%%----------------------------------------------------
-module(week_card).
-export([
    gm_before/1
    ,init/0
    ,activate/2
    ,zero_flush/1
]).
-include("common.hrl").
-include("role.hrl").
-include("log.hrl").
-include("week_card.hrl").
-include("item.hrl").

%% 提前一天
-spec gm_before(#role{}) -> {ok, #role{}}.
gm_before(Role = #role{m_week_card = MWeekCard = #m_week_card{list = List}}) ->
    NewList = [WeekCard#week_card{end_time = EndTime - ?day_s} || WeekCard =  #week_card{end_time = EndTime} <- List],
    NRole = Role#role{m_week_card = MWeekCard#m_week_card{list = NewList}},
    {ok, NRole}.

%% 初始化
-spec init() -> #m_week_card{}.
init() -> #m_week_card{}.

%% 激活周卡
-spec activate(#role{}, pos_integer()) -> #role{}.
activate(Role, WeekCardId) ->
    Reward = gift_data:get_week_reward(WeekCardId),
    MailReward = gift_data:get_week_mail_reward(WeekCardId),
    MailDay = gift_data:get_week_mail_day(WeekCardId),
    GL = format:val_to_gain(Reward, week_card_reward),
    case role_gain:do(Role, GL) of
        {ok, Role1 = #role{m_week_card = MWeekCard = #m_week_card{next_id = NextId, list = List}}} ->
            #item_base{name = Name} = item_data:get(WeekCardId),
            log:log_gain(GL, Role, Role1, ?LS("周卡激活"), util:fbin("激活周卡类型~w", [WeekCardId])),
            NowZero = date:unixtime(zero),
            EndTime = NowZero + ?day_s(MailDay),
            NewWeekCard = #week_card{id = NextId, week_id = WeekCardId, start_time = NowZero, end_time = EndTime, gain_num = 1},
            NewList = [NewWeekCard | List],
            Role2 = Role1#role{m_week_card = MWeekCard#m_week_card{next_id = NextId + 1, list = NewList}},
            Title = util:fbin(?T("【~ts】第1天奖励"), [Name]),
            Content = util:fbin(?T("亲爱的冒险者大人，这是小助手为您奉上今日【~ts】的每日奖励，请注意查收哦"), [Name]),
            Remark = util:fbin(?LS("~w周卡~w天"), [WeekCardId, 1]),
            {Assets, Items} = format:split_assets_items(MailReward),
            {ok, NRole} = mail:add(Role2, {Title, Content, Assets, Items, Remark, ?day_s + date:unixtime()}),
            NRole;
        _ ->
            ?ERR("~ts激活~w周卡失败了", [Role#role.name, WeekCardId]),
            Role
    end.

%% @doc 零点刷新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_week_card = #m_week_card{list = List}}) ->
    {Role1 = #role{m_week_card = MWeekCard}, NewList} = reward(List, [], Role),
    Role2 = Role1#role{m_week_card = MWeekCard#m_week_card{list = NewList}},
    NRole = overdue(Role2),
    {ok, NRole}.

%% 未领取的奖励通过邮件发放
reward([], NewList, Role) ->
    {Role, NewList};
reward([WeekCard = #week_card{week_id = WeekCardId, start_time = StarTime, end_time = EndTime, gain_num = GainNum} | Other], List, Role) ->
    Now = date:unixtime(),
    NowZero = date:unixtime(zero),
    RestDay = util:if_true(Now >= EndTime, 0, (EndTime - NowZero) div ?day_s),
    MaxDay = gift_data:get_week_mail_day(WeekCardId),
    From = max(GainNum + 1, ((NowZero - StarTime) div ?day_s - MaxDay)), %% 若过了最大值时间，则不补发了
    To = MaxDay - RestDay + 1,
    ?DEBUG("[~ts]发放周卡Id:~w奖励:~w", [Role#role.name, WeekCardId, {From, To}]),
    {ok, NRole} = do_reward(Role, WeekCardId, From, To, MaxDay),
    NewGainNum = max(GainNum, To),
    NewWeekCard = WeekCard#week_card{gain_num = NewGainNum},
    NewList = [NewWeekCard | List],
    reward(Other, NewList, NRole).

%% 发放邮件
do_reward(Role, WeekCardId, From, To, MaxDay) when To >= From andalso From =< MaxDay->
    #item_base{name = Name} = item_data:get(WeekCardId),
    Rewards = gift_data:get_week_mail_reward(WeekCardId),
    {Assets, Items} = format:split_assets_items(Rewards),
    Title = util:fbin(?T("【~ts】第~w天奖励"), [Name, From]),
    Content = util:fbin(?T("亲爱的冒险者大人，这是小助手为您奉上今日【~ts】的每日奖励，请注意查收哦"), [Name]),
    Remark = util:fbin(?LS("~w周卡~w天"), [WeekCardId, From]),
    {ok, NewRole} = mail:add(Role, {Title, Content, Assets, Items, Remark, ?day_s + date:unixtime()}),
    do_reward(NewRole, WeekCardId, From + 1, To, MaxDay);
do_reward(NewRole, _, _, _, _) ->
    {ok, NewRole}.

%% 过期的周卡就去除掉
overdue(Role = #role{m_week_card = MWeekCard = #m_week_card{list = List}}) ->
    Now = date:unixtime(),
    NewList = [WeekCard || WeekCard = #week_card{end_time = EndTime} <- List, EndTime > Now], %% 没过期的保留
    Role#role{m_week_card = MWeekCard#m_week_card{list = NewList}}.




