%%----------------------------------------------------
%% 成长之路初始化任务
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(room_grow_init).
-export([
    do/3
]).
-include("common.hrl").
-include("role.hrl").
-include("quest.hrl").
-include("partner.hrl").
-include("friend.hrl").
-include("endless.hrl").
-include("star.hrl").

-define(update_prog(Val),
    #quest_progress{target_val = TarVal, value = OldVal} = Prog,
    if
        Val >= TarVal -> [Prog#quest_progress{finish = ?true, value = TarVal}];
        Val > OldVal -> [Prog#quest_progress{value = Val}];
        true -> [Prog]
    end
).

%% doc 初始化所有进度 给每个进度分配一个唯一ID标志 对特殊进度作是否达成判断
-spec do(#role{}, Progress::list(), QuestId :: pos_integer()) -> NewProgs::list().
do(Role, Progress, QuestId) ->
    do(Role, Progress, QuestId, 0, []).

%%------------------------------
%% 内部方法
%%------------------------------

do(_Role, [], _QuestId, _Id, []) -> [];
do(_Role, [], _QuestId, _Id, Progress) -> lists:reverse(Progress);
do(Role, [Prog = #quest_progress{} | _], QuestId, Id, _Progress) ->
    update(Prog#quest_progress{id = Id}, QuestId, Role).

%% 角色创建
update(#quest_progress{label = r_evt_role_create}, _QuestId, #role{reg_time = RegTime}) ->
    {finish, #{time => RegTime}};

%% 合成第一个6星英雄
update(Prog = #quest_progress{label = r_evt_hero_compose, target = Target, param = [{bind_star,NeedStar}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = L}}) ->
    Num = length([ok || #partner{star = Star} <- L, Star >= NeedStar]),
    case Num >= Target of
        true ->
            finish;
        _ ->
            ?update_prog(Num)
    end;

%% 添加第X个好友
update(Prog = #quest_progress{label = r_evt_friend_add, target = Target}, _QuestId, Role) ->
    FL = friend_lib:local_friends(Role) ++ friend_lib:cross_friends(Role),
    Num = length(FL),
    case Num >= Target of
        true when Target == 100 ->
            [#friend_tmp{ctime = Time, name = Name}|_] = lists:reverse(lists:keysort(#friend_tmp.ctime, FL)),
            {finish, #{time => Time, friend_name => Name}};
        true -> finish;
        _ ->
            ?update_prog(Num)
    end;

%%%% 等级满足
%%update(Prog = #quest_progress{label = r_evt_role_lev, target_val = TargetVal}, _QuestId, #role{lev = Lev}) ->
%%    case Lev >= TargetVal of
%%        true ->
%%            finish;
%%        _ ->
%%            ?update_prog(Lev)
%%    end;

%%%% 战力满足
%%update(Prog = #quest_progress{label = r_evt_power, target_val = TargetVal}, _QuestId, #role{power = Power}) ->
%%    case Power >= TargetVal of
%%        true ->
%%            finish;
%%        _ ->
%%            ?update_prog(Power)
%%    end;
%%
%%%% 试炼塔
%%update(Prog = #quest_progress{label = r_evt_star_tower_floor, target_val = TargetVal}, _QuestId, #role{m_star_tower = #m_star_tower{max_tower = MaxPower}}) ->
%%    case MaxPower >= TargetVal of
%%        true -> finish;
%%        _ ->
%%            ?update_prog(MaxPower)
%%    end;
%%
%%%% 无尽试炼关卡满足
%%update(Prog = #quest_progress{label = r_evt_endless_pass, target = Target}, _QuestId, #role{m_endless = #m_endless{max_id = MaxId}}) ->
%%    case MaxId >= Target of
%%        true -> finish;
%%        _ -> [Prog]
%%    end;

%% 当前已注册时间
update(Prog = #quest_progress{label = r_evt_role_register_days, target = Target}, _QuestId, #role{reg_time = RegTime}) ->
    RegDay = date:day_diff(date:unixtime(), RegTime) + 1,
    case RegDay > Target of
        true -> finish;
        _ -> [Prog]
    end;

%%%% 被关注达到了X次
%%update(Prog = #quest_progress{label = r_evt_room_liked, target = Target}, _QuestId, #role{id = RoleId}) ->
%%    FanseNum = role_room_mgr:get_fans_num(RoleId),
%%    case FanseNum >= Target of
%%        true -> finish;
%%        _ -> [Prog]
%%    end;

%% 获得X个X星英雄
update(Prog = #quest_progress{label = r_evt_partner_get, target_val = Target, param = [{bind_star, NeedStar}]}, _QuestId, #role{partner_bag = #partner_bag{partner_list = L}}) ->
    Num = length([ok || #partner{star = Star} <- L, Star >= NeedStar]),
    case Num >= Target of
        true -> finish;
        _ ->
            ?update_prog(Num)
    end;

update(Prog, _QuestId, _Role) ->
    [Prog].

