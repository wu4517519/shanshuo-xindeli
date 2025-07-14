%%----------------------------------------------------
%% 共鸣石碑提炼
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(resonate_extract).
-export([
    gm_extract_award/1
    ,gm_set_do_num/2
    ,init/0
    ,login/1
    ,info/1
    ,extract_start/2
    ,extract_stop/1
    ,extract_award/1
    ,apply_timer/1
    ,zero_flush/1
    ,point/1
]).
-include("common.hrl").
-include("role.hrl").
-include("resonate.hrl").
-include("assets.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("timer.hrl").
-include("trigger.hrl").

gm_set_do_num(Role = #role{m_resonate_extract = MR = #m_resonate_extract{all_num = AllNum, do_num = DoNum, get_num = GetNum}}, AddNum) ->
    NewDoNum = min(AllNum - GetNum, DoNum + AddNum),
    NRole = Role#role{m_resonate_extract = MR#m_resonate_extract{do_num = NewDoNum, do_end_time = date:unixtime()}},
    info(NRole),
    {ok, NRole}.

%% 快速完成炼金
gm_extract_award(Role = #role{m_resonate_extract = MR = #m_resonate_extract{all_num = AllNum, do_num = DoNum, get_num = GetNum}}) ->
    NewDoNum = AllNum - GetNum,
    Role1 = Role#role{m_resonate_extract = MR#m_resonate_extract{do_num = NewDoNum, do_end_time = date:unixtime()}},
    NRole = role_timer:del(resonate_extract_timer, Role1),
    info(NRole),
    {ok, NRole}.

%% @doc 初始化
init() -> #m_resonate_extract{}.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role) ->
    ResonateLev = resonate_lib:get_lev(Role),
    NeedTime = resonate_data:get_extract_need_time(ResonateLev),
    Now = date:unixtime(),
    NewRole =
        case resonate_lib:check_open(Role) of
            true ->
                login_check(Role, NeedTime, Now);
            _ ->
                do_close_mail(Role)
        end,
    {ok, NewRole}.
% 石碑等级调整导致关闭处理
do_close_mail(Role = #role{m_resonate_extract = MR = #m_resonate_extract{all_num = AllNum, do_num = DoNum, get_num = GetNum, do_end_time = EndTime}}) when AllNum > (DoNum + GetNum)  ->
    MailNum = AllNum - DoNum - GetNum,
    MailItems = [{ExpendId, MailNum * ExpendNum} || {ExpendId, ExpendNum} <- resonate_data:get_const(single_refine_consume)],
    case MailItems of
        [] ->
            ?INFO("[~ts]石碑关闭时处理返回异常，返回数量:~w, 返回内容:~w", [Role#role.name, {AllNum, DoNum, GetNum, MailNum}, MailItems]),
            Role;
        _ -> %% 当前提炼时间小于等于当前时间时，do_num加1，计算下一个提炼结束时间
            Now = date:unixtime(),
            ?INFO("[~ts]石碑关闭时处理返回，返回数量:~w, 返回内容:~w", [Role#role.name, {AllNum, DoNum, GetNum, MailNum}, MailItems]),
            NewMR =
            case DoNum of
                0 ->
                    MR#m_resonate_extract{all_num = 0, do_num = 0, get_num = 0, do_end_time = 0};
                _ ->
                    MR#m_resonate_extract{get_num = AllNum - DoNum, do_end_time = Now, is_point = ?true}
            end,
            NRole = Role#role{m_resonate_extract = NewMR},
            {Assets, Items} = format:split_assets_items(MailItems),
            {ok, NewRole} = mail:add(NRole, {?T("魔液炼金返还"), ?T("亲爱的冒险家您好，由于共鸣晶碑开启等级调整，系统自动返还您当前未完成炼金的英雄经验，已提炼的【天晶魔液】，在晶碑再次开启后可直接领取。以下是返还的英雄经验："), Assets, Items, ?LS("魔液炼金返还"), ?day_s + Now}),
            NewRole
    end;
do_close_mail(Role) ->
    Role.

% 登录时计算
login_check(Role = #role{m_resonate_extract = MR = #m_resonate_extract{all_num = AllNum, do_num = DoNum, get_num = GetNum, do_end_time = EndTime}}, NeedTime, Now) when AllNum > (DoNum + GetNum) ->
    case EndTime > Now of
        true ->  %% 当前提炼时间大于当前时间时，直接设置定时器
            set_timer(Role);
        _ -> %% 当前提炼时间小于等于当前时间时，do_num加1，计算下一个提炼结束时间
            NewDoNum = DoNum + 1,
            NewMR = MR#m_resonate_extract{do_num = NewDoNum, do_end_time = EndTime + NeedTime},
            login_check(Role#role{m_resonate_extract = NewMR}, NeedTime, Now)
    end;
login_check(Role, _NeedTime, _Now) ->
    Role.

%% @doc 提炼信息
-spec info(#role{}) -> ok.
info(#role{m_resonate_extract = #m_resonate_extract{all_num = AllNum, do_num = DoNum, get_num = GetNum, do_end_time = EndTime, is_point = IsPoint}}) ->
    sys_conn:pack_send(26410, {AllNum, DoNum, GetNum, EndTime, IsPoint}).

%% @doc 0点更新
-spec zero_flush(#role{}) -> #role{}.
zero_flush(Role = #role{m_resonate_extract = MR}) ->
    Role#role{m_resonate_extract = MR#m_resonate_extract{is_point = ?true}}.

%% @doc 提炼红点点击
-spec point(#role{}) -> #role{}.
point(Role = #role{m_resonate_extract = MR}) ->
    Role#role{m_resonate_extract = MR#m_resonate_extract{is_point = ?false}}.

%% @doc 提炼设置开始
-spec extract_start(#role{}, AllNum :: integer()) -> {ok, #role{}}.
extract_start(Role = #role{m_resonate_extract = #m_resonate_extract{all_num = 0}}, AllNum) when AllNum > 0 ->
    case resonate_lib:check_open(Role) of
        {false, Msg} -> {false, Msg};
        _ ->
            ResonateLev = resonate_lib:get_lev(Role),
            LimitNum = resonate_data:get_extract_limit_num(ResonateLev),
            NeedTime = resonate_data:get_extract_need_time(ResonateLev),
            case AllNum > LimitNum of
                true ->
                    {false, ?T("超出可提炼上限")};
                _ when NeedTime > 0 ->
                    Expend = [{ExpendId, AllNum * ExpendNum} || {ExpendId, ExpendNum} <- resonate_data:get_const(single_refine_consume)],
                    Loss = format:val_to_loss(Expend, resonate_extract_start),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole = #role{m_resonate_extract = MR}} ->
                            log:log_gain(Loss, Role, NRole, ?log_resonate_extract, util:fbin(?T("提炼开始,石碑等级:~w, 提炼数量:~w"), [ResonateLev, AllNum])),
                            Now = date:unixtime(),
                            NewMR = MR#m_resonate_extract{start_time = Now, all_num = AllNum, do_num = 0, get_num = 0, do_end_time = Now + NeedTime},
                            NewRole1 = NRole#role{m_resonate_extract = NewMR},
                            NewRole2 = set_timer(NewRole1),
                            NewRole = role_trigger:fire(#evt_extract_start{}, NewRole2),
                            log:save(join, {NewRole, ?LS("功能玩法"), ?LS("石碑提炼")}),
                            info(NewRole),
                            {ok, NewRole};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    ?ERR("共鸣石碑提炼配置所需时间出错, 存在提炼时间为0的配置:~w", [ResonateLev]),
                    {false, ?T("参数错误")}
            end
    end;
extract_start(_Role, _AllNum) ->
    {false, ?T("已经在提炼中")}.

%% @doc 提炼提前结束
-spec extract_stop(#role{}) -> {ok, #role{}}.
extract_stop(Role = #role{m_resonate_extract = #m_resonate_extract{all_num = AllNum, do_num = DoNum, get_num = GetNum}}) when AllNum > 0 ->
    case AllNum > (DoNum + GetNum) of
        true ->
            Item1 = [{ExpendId, (AllNum - DoNum - GetNum) * ExpendNum} || {ExpendId, ExpendNum} <- resonate_data:get_const(single_refine_consume)],
            Items = case DoNum > 0 of
                true ->
                    ItemId = resonate_data:get_const(alchemy_goods),
                    item_lib:merge(Item1, [{ItemId, DoNum}]);
                _ ->
                    Item1
            end,
            Gain = format:val_to_gain(Items, resonate_extract_stop),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole = #role{m_resonate_extract = MR}} ->
                    log:log_gain(Gain, Role, NRole, ?log_resonate_extract, util:fbin(?T("石碑提炼提前结束, 总数:~w, 待领取:~w, 已领取:~w"), [AllNum, DoNum, GetNum])),
                    NewMR = MR#m_resonate_extract{all_num = 0, do_num = 0, get_num = 0, do_end_time = 0},
                    NewRole1 = NRole#role{m_resonate_extract = NewMR},
                    NewRole = role_timer:del(resonate_extract_timer, NewRole1),
                    info(NewRole),
                    {ok, NewRole};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("已经全部提炼完成")}
    end;
extract_stop(_Role) ->
    {false, ?T("未开始提炼")}.

%% @doc 提炼领取
-spec extract_award(#role{}) -> {ok, #role{}}.
extract_award(Role = #role{m_resonate_extract = #m_resonate_extract{all_num = AllNum, do_num = DoNum, get_num = GetNum}}) when DoNum > 0 ->
    ItemId = resonate_data:get_const(alchemy_goods),
    Items = [{ItemId, DoNum}],
    Gain = format:val_to_gain(Items, resonate_extract_award),
    case role_gain:do_notice(Role, Gain) of
        {ok, NRole = #role{m_resonate_extract = MR}} ->
            log:log_gain(Gain, Role, NRole, ?log_resonate_extract, util:fbin(?T("石碑提炼领取道具, 总数:~w, 待领取:~w, 已领取:~w"), [AllNum, DoNum, GetNum])),
            NewMR = case  AllNum =< (GetNum + DoNum) of
                        false ->
                            MR#m_resonate_extract{do_num = 0, get_num = GetNum + DoNum};
                        _ ->
                            MR#m_resonate_extract{all_num = 0, do_num = 0, get_num = 0}
            end,
            NRole2 = NRole#role{m_resonate_extract = NewMR},
            NewRole = role_trigger:fire(#evt_extract_award{}, NRole2),
            info(NewRole),
            {ok, NewRole};
        {false, #gain{msg = Msg}} ->
            {false, Msg}
    end;
extract_award(#role{m_resonate_extract = #m_resonate_extract{all_num = AllNum}}) when AllNum =< 0 ->
    {false, ?T("尚未开始提炼")};
extract_award(_Role) ->
    {false, ?T("没有可收获的道具")}.

%% 设置定时器
set_timer(Role = #role{m_resonate_extract = #m_resonate_extract{all_num = AllNum, do_num = DoNum, get_num = GetNum, do_end_time = DoEndTime}}) when AllNum > (DoNum + GetNum) ->
    TimeOut = max(1, DoEndTime - date:unixtime()),
    Timer1 = #timer{id = resonate_extract_timer, timeout = TimeOut * 1000, times = 1, m = ?MODULE, f = apply_timer, a = []},
    role_timer:set(Timer1, Role);
set_timer(Role) ->
    Role.

%% 定时处理
apply_timer(Role = #role{m_resonate_extract = MR = #m_resonate_extract{all_num = AllNum, do_num = DoNum, get_num = GetNum}}) when AllNum > (DoNum + GetNum) ->
    ResonateLev = resonate_lib:get_lev(Role),
    NeedTime = resonate_data:get_extract_need_time(ResonateLev),
    case AllNum =< (DoNum + GetNum + 1) of
        true ->
            NewMR = MR#m_resonate_extract{do_num = DoNum + 1, do_end_time = date:unixtime()},
            NewRole = Role#role{m_resonate_extract = NewMR},
            info(NewRole),
            {ok, NewRole};
        _ ->
            NewMR = MR#m_resonate_extract{do_num = DoNum + 1, do_end_time = date:unixtime() + NeedTime},
            NewRole1 = Role#role{m_resonate_extract = NewMR},
            NewRole = set_timer(NewRole1),
            info(NewRole),
            {ok, NewRole}
    end;
apply_timer(Role) ->
    ?ERR("[~ts]~w定时器异常，在完全结束提炼后，仍然有定时器执行", [Role#role.name, Role#role.id]),
    {ok, Role}.