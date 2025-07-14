%%----------------------------------------------------
%% 家园
%%
%% @author 
%%----------------------------------------------------
-module(home).
-export([
    gm_set_hook_time/2
    ,login/1
    ,zero_flush/1
    ,apply_hook_timer/1
    ,take_hook_items/1
    ,push_change_worship/1
    ,push_change_data/1
    ,push_red_point/1
    ,init/0
    ,check_open/1
    ,enter/2
    ,visit/3
    ,push_info/1
    ,first_choose/2
    ,put_furniture/5
    ,calc_soft/1
    ,activate_look/2
    ,use_look/2
    ,rand_list/1
    ,get_log/1
    ,rename/2
    ,fire/2
    ,push_set_list/1
    ,take_set_reward/2
    ,get_ranks/1
    ,get_rank_list/3
    ,set_main_floor/2
    ,item_activate_look/2
]).
-include("common.hrl").
-include("role.hrl").
-include("home.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("var.hrl").
-include("trigger.hrl").
-include("timer.hrl").
-include("assets.hrl").
-include("cluster_dynamic_group.hrl").
-include("role_room.hrl").

%% 增加挂机时间
gm_set_hook_time(Role = #role{m_home = MHome}, Hour) ->
    LastHookTime = date:unixtime() - ?hour_s(Hour),
    NRole = Role#role{m_home = MHome#m_home{last_hook_time = LastHookTime}},
    online(NRole).

%% 初始化
init() -> #m_home{}.

%% 登陆
-spec login(#role{}) -> ok.
login(Role) ->
    case check_open(Role) of
        true ->
            {ok, RandVisit} = role_convert:do(home_rand_visit, Role),
            home_mgr:sync_rand_visit(RandVisit),
            online(Role);
        _ ->
            ok
    end.

%% 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_home = MHome}) ->
    NRole = Role#role{m_home = MHome#m_home{worship = 0, worship_list = [], day_visitors = []}},
    {ok, NRole}.

%% @doc 上线准备好处理
online(Role = #role{m_home = MHome = #m_home{last_hook_time = LastHookTime, acc_hook_time = AccHookTime, acc_hook_items = AccHookItems}}) ->
    case check_open(Role) of
        true ->
            Now = date:unixtime(),
            MaxLimit = home_data:get_const(homecoin_hoarding_limit),
            NTime = min(min(Now - LastHookTime, ?hour_s(MaxLimit)), ?hour_s(MaxLimit) - AccHookTime),
            BaseNum = util:floor(NTime / ?hour_s),
            case BaseNum > 0 of
                true ->
                    NewAccHookTime = AccHookTime + BaseNum * ?hour_s,
                    {_, MaxFloorSoft} = calc_max_soft_floor(Role),
                    LimitMaxSoft = min(MaxFloorSoft, home_data:get_const(comfort_limit)),
                    AddItems = [{?assets_home_coin, home_data:make_home_coin(LimitMaxSoft) * BaseNum}],
                    NewAccHookItems = item_lib:merge(AddItems, AccHookItems),
                    NewLastHookTime = LastHookTime + ?hour_s(BaseNum),
                    NRole = Role#role{m_home = MHome#m_home{last_hook_time = NewLastHookTime, acc_hook_time = NewAccHookTime, acc_hook_items = NewAccHookItems}},
                    {ok, set_hook_timer(NRole)};
                _ ->
                    {ok, set_hook_timer(Role)}
            end;
        _ ->
            {ok, Role}
    end.

%% 推送点赞数改变
-spec push_change_worship(#role{}) -> ok.
push_change_worship(#role{id = RoleId}) ->
    NewWorship = var:get_role_var(RoleId, other, ?var_role_var_worship_home, 0),
    sys_conn:pack_send(26012, {NewWorship}),
    ok.

%% 推送部分变化的数据更新
push_change_data(#role{m_home = #m_home{acc_hook_time = AccHookTime, worship = WorshipNum, max_soft = MaxSoft}}) ->
    RestWorship = max(0, home_data:get_const(day_praise_limit) - WorshipNum),
    sys_conn:pack_send(26015, {RestWorship, AccHookTime, MaxSoft}),
    ok.

%% @doc 推送访客记录红点
-spec push_red_point(#role{}) -> ok.
push_red_point(#role{id =RoleId, m_home = #m_home{acc_hook_time = AccHookTime}}) ->
    N = var:get_role_var(RoleId, other, ?var_role_var_home_visit, 0),
    Flag = util:if_true(N > 0, 1, 0),
    HookFlag = util:if_true(AccHookTime >= ?hour_s(home_data:get_const(coin_redpoint_time_condition)), 1, 0),
    sys_conn:pack_send(26018, {Flag, HookFlag}),
    ok.

%% @doc 设置挂机定时器
-spec set_hook_timer(#role{}) -> #role{}.
set_hook_timer(Role = #role{m_home = #m_home{acc_hook_time = AccHookTime, last_hook_time = LastHookTime}}) ->
    case AccHookTime >= ?hour_s(home_data:get_const(homecoin_hoarding_limit)) of
        true ->
            Role;
        _ ->
            Now = date:unixtime(),
            RestTime = max(1, ?hour_s - (Now - LastHookTime)),
            role_timer:set(#timer{id = home_hook_timer, timeout = RestTime * 1000, times = 1, m = ?MODULE, f = apply_hook_timer}, Role)
    end.

%% @doc 定时挂机奖励
-spec apply_hook_timer(#role{}) -> {ok, #role{}}.
apply_hook_timer(Role = #role{m_home = MHome = #m_home{acc_hook_time = AccHookTime, acc_hook_items = AccHookItems}}) ->
    case min(AccHookTime + ?hour_s, ?hour_s(home_data:get_const(homecoin_hoarding_limit))) of
        AccHookTime ->
            {ok, Role};
        NewAccHookTime ->
            {_, MaxFloorSoft} = calc_max_soft_floor(Role),
            LimitMaxSoft = min(MaxFloorSoft, home_data:get_const(comfort_limit)),
            AddItems = [{?assets_home_coin, home_data:make_home_coin(LimitMaxSoft)}],
            NewItems = item_lib:merge(AddItems, AccHookItems),
            NRole = Role#role{m_home = MHome#m_home{last_hook_time = date:unixtime(), acc_hook_time = NewAccHookTime, acc_hook_items = NewItems}},
            push_change_data(NRole),
            {ok, set_hook_timer(NRole)}
    end.

%% 领取挂机奖励
-spec take_hook_items(#role{}) -> {false, binary()} | {ok, #role{}}.
take_hook_items(#role{m_home = #m_home{acc_hook_items = []}}) ->
    {false, ?T("需要累计一定收益才能领取")};
take_hook_items(Role = #role{m_home = MHome = #m_home{soft = Soft, acc_hook_time = AccHookTime, acc_hook_items = AccHookItems, last_hook_time = LastHookTime}}) ->
    GL = format:val_to_gain(AccHookItems, home_hook),
    case role_gain:do_notice(Role, GL) of
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {ok, Role1} ->
            log:log_gain(GL, Role, Role1, ?LS("家园玩法"), util:fbin("家园币挂机~w秒，舒适度~w", [AccHookTime, Soft])),
            NewLastHookTime = util:if_true(AccHookTime >= ?hour_s(home_data:get_const(homecoin_hoarding_limit)), date:unixtime(), LastHookTime), %% 假如领取时已达到上限，则重置一下重新开始
            Role2 = Role1#role{m_home = MHome#m_home{acc_hook_items = [], acc_hook_time = 0, last_hook_time = NewLastHookTime}},
            Role3 = role_trigger:fire(#evt_gain_home_coin{}, Role2),
            NRole = set_hook_timer(Role3),
            push_change_data(NRole),
            {ok, NRole}
    end.

%% 检查家园是否开启
-spec check_open(#role{}) -> boolean().
check_open(#role{lev = Lev, m_home = #m_home{look_id = LookId, list = ItemList}}) ->
    case LookId =/= 0 andalso ItemList =/= [] andalso Lev >= home_data:get_const(open_lev) of  %% 初始化了必有墙壁和地板，所以也作为判断依据
        true -> true;
        _ -> false
    end.

%% 进入自己房间
-spec enter(#role{}, pos_integer()) -> {false, bitstring()} | {ok, tuple(), #role{}} | {ok, tuple()}.
enter(Role = #role{id = RoleId, name = Name, m_home = MHome = #m_home{acc_hook_time = AccHookTime, look_id = LookId, list = ItemList, worship = WorshipNum, open_floor = ROpenFloor, max_sum_soft = MaxSumSoft, floor_list = RFloorList}}, Floor) ->
    Cond = [{lev, home_data:get_const(open_lev)}, {finish_room_feat, home_data:get_const(open_experience_condition)}],
    case LookId =:= 0 of
        true ->
            {false, ?T("未选择形象")};
        _ ->
            case role_misc:check_open_cond(Cond, Role) of
                true ->
                    Now = date:unixtime(),
                    case home_lib:lookup(RoleId) of
                        {ok, Home = #home{name = HomeName, soft = Soft, wall_bid = WallBid, land_bid = LandBid, home_unit = HomeUnit, main_floor = MainFloor, floor_list = FloorList, open_floor = OpenFloor}} ->
                            NowFloor = util:if_true(Floor =< 0, MainFloor, Floor),
                            Visitors = home_lib:get_visit(RoleId),
                            CliL = [{RidT, SrvIdT, NameT, LookIdT} || #home_visitor{id = {RidT, SrvIdT}, name = NameT, time = Time, look_id = LookIdT} <- Visitors, Time + ?hour_s(home_data:get_const(visitor_show_time)) > Now],
                            Worship = var:get_role_var(RoleId, other, ?var_role_var_worship_home, 0),
                            RestWorship = max(0, home_data:get_const(day_praise_limit) - WorshipNum),
                            case NowFloor == 1 of
                                true ->
                                    {MaxSoftFloor, MaxFloorSoft} = calc_max_soft_floor(Role),
                                    OtherBid = calc_other_bid(Role, NowFloor),
                                    CliData = {HomeName, LookId, Worship, RestWorship, Soft, WallBid, LandBid, HomeUnit, CliL, AccHookTime, NowFloor, MainFloor, MaxSoftFloor, MaxSumSoft, OtherBid, MaxFloorSoft},
                                    NRole = role_trigger:fire(#evt_enter_home{}, Role),
                                    {ok, NRole, CliData};
                                _ ->
                                    case lists:keyfind(NowFloor, #home_floor.floor, FloorList) of
                                        #home_floor{wall_bid = WallBid2, land_bid = LandBid2, home_unit = HomeUnit2, soft = Soft2} ->
                                            {MaxSoftFloor, MaxFloorSoft} = calc_max_soft_floor(Role),
                                            OtherBid = calc_other_bid(Role, NowFloor),
                                            CliData = {HomeName, LookId, Worship, RestWorship, Soft2, WallBid2, LandBid2, HomeUnit2, CliL, AccHookTime, NowFloor, MainFloor, MaxSoftFloor, MaxSumSoft, OtherBid, MaxFloorSoft},
                                            NRole = role_trigger:fire(#evt_enter_home{}, Role),
                                            {ok, NRole, CliData};
                                        false ->  %% 新层暂时放在这里进行初始化，以后改需求再说吧
                                            Cond2 = home_data:open_floor(NowFloor),
                                            case role_misc:check_open_cond(Cond2, Role) of
                                                true ->
                                                    DefaultSoft = home:calc_soft([?home_unit_land_all_default, ?home_unit_wall_all_default]),  %% 默认地板和墙壁
                                                    HomeFloor = #home_floor{floor = NowFloor, wall_bid = ?home_unit_wall_all_default, land_bid = ?home_unit_land_all_default, soft = DefaultSoft},
                                                    NewFloorList = lists:keystore(NowFloor, #home_floor.floor, FloorList, HomeFloor),
                                                    NewHome = Home#home{floor_list = NewFloorList, open_floor = [NowFloor | OpenFloor]},
                                                    home_mgr:update_ets(NewHome, all),
                                                    NewRFloorList = [{NowFloor, DefaultSoft, [{?home_unit_land_all_default, 1}, {?home_unit_wall_all_default, 1}]} | RFloorList],
                                                    Role1 = Role#role{m_home = MHome#m_home{open_floor = [NowFloor | ROpenFloor], floor_list = NewRFloorList, max_sum_soft = MaxSumSoft + DefaultSoft}},
                                                    NRole = role_trigger:fire(#evt_enter_home{}, Role1),
                                                    {MaxSoftFloor, MaxFloorSoft} = calc_max_soft_floor(NRole),
                                                    OtherBid = calc_other_bid(NRole, NowFloor),
                                                    CliData = {HomeName, LookId, Worship, RestWorship, DefaultSoft, ?home_unit_wall_all_default, ?home_unit_land_all_default, [], CliL, AccHookTime, NowFloor, MainFloor, MaxSoftFloor, MaxSumSoft + DefaultSoft, OtherBid, MaxFloorSoft},
                                                    {ok, NRole, CliData};
                                                {false, Msg} ->
                                                    {false, Msg}
                                            end
                                    end
                            end;
                        false ->  %% 若没有，则进行初始化操作
                            case ItemList of
                                [_ | _] ->
                                    ?ERR("~ts玩家居然在布置家园后还要进行初始化操作~w", [Name, ItemList]),
                                    {false, ?T("家园处于异常状况")};
                                _ ->
                                    Gain = format:val_to_gain([{?assets_home_coin, home_data:get_const(initial_homecoin_reward)}], init_home),
                                    case role_gain:do(Role, Gain) of
                                        {ok, NRole} ->
                                            log:log_gain(Gain, Role, NRole, ?LS("家园玩法"), ?LS("初始化家园奖励")),
                                            DefaultSoft = home:calc_soft([?home_unit_land_all_default, ?home_unit_wall_all_default]),  %% 默认地板和墙壁
                                            HomeName = <<Name/binary, "的家园"/utf8>>,
                                            Home = #home{id = RoleId, bid = Name, name = HomeName, look_id = LookId, wall_bid = ?home_unit_wall_all_default, land_bid = ?home_unit_land_all_default, soft = DefaultSoft, open_floor = [1], main_floor = 1},
                                            home_mgr:update_ets(Home, ets),  %% 先保存在ETS中
                                            Role1 = NRole#role{m_home = MHome#m_home{last_hook_time = Now, soft = DefaultSoft, max_soft = DefaultSoft, max_sum_soft = DefaultSoft, list = [{?home_unit_land_all_default, 1}, {?home_unit_wall_all_default, 1}], open_floor = [1], main_floor = 1}},
                                            CliData = {HomeName, LookId, 0, home_data:get_const(day_praise_limit), DefaultSoft, ?home_unit_wall_all_default, ?home_unit_land_all_default, [], [], 0, 1, 1, 1, DefaultSoft, [], DefaultSoft},
                                            Role2 = role_trigger:fire([#evt_first_enter_home{}, #evt_enter_home{}, #evt_home_soft{soft = DefaultSoft}], Role1),
                                            Role3 = set_hook_timer(Role2),
                                            Role4 = fire(Role3, #evt_get_item{base_id = ?home_unit_land_all_default}), %% 也激活一下套装奖励，而且为了避免提前获得家具，所以使用这种保险的方式激活
                                            NewRole = fire(Role4, #evt_get_item{base_id = ?home_unit_wall_all_default}),
                                            {ok, RandVisit} = role_convert:do(home_rand_visit, NewRole),
                                            home_mgr:sync_rand_visit(RandVisit),
                                            friend:save_info(NewRole),
                                            role_robot:sync_role(NewRole),
                                            sys_conn:pack_send(26017, {?true}),
                                            {ok, NewRole, CliData};
                                        _ ->
                                            {false, ?T("初始化家园失败")}
                                    end
                            end
                    end;
                {false, Msg} ->
                    {false, Msg};
                _ ->
                    {false, ?T("未满足开放条件")}
            end
    end.

%% 访问别人的家园
-spec visit(#role{}, role_id(), pos_integer()) -> {false, bitstring()} | {ok, #role{}, tuple()}.
visit(#role{id = RoleId}, RoleId, _) ->
    {false, ?T("这是你自己的家园啦")};
visit(Role = #role{id = RoleId = {Rid, SrvId}, name = RoleName, face_id = Face, lev = Lev, m_home = MHome = #m_home{soft = MySoft, look_id = LookId, last_visitors = LastVisitors, day_visitors = DayVisitors}}, TarRoleId = {TarRid, TarSrvId}, Floor0) ->
    case check_open(Role) of
        true ->
            case home_lib:cluster_lookup(TarRoleId) of
                {ok, #home{name = HomeName, look_id = TarLookId, soft = Soft0, wall_bid = WallBid0, land_bid = LandBid0, home_unit = HomeUnit0, bid = TarName, floor_list = FloorList, main_floor = MainFloor, open_floor = OpenFloor}} ->
                    Floor = util:if_true(Floor0 =< 0, MainFloor, Floor0),
                    case lists:member(Floor, OpenFloor) of
                        true ->
                            Visitors = home_lib:cluster_get_visit(TarRoleId),
                            Now = date:unixtime(),
                            HomeVisitor = #home_visitor{id = RoleId, name = RoleName, look_id = LookId, time = Now},
                            IsFriend = util:if_true(friend_lib:is_friend(Role, TarRoleId), ?true, ?false),
                            {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
                            cluster_lib:cast(element(2, TarRoleId), home_mgr, info, [{visit, TarRoleId, IsFriend, Face, FaceFile, FaceUpdateTime, Lev, HomeVisitor, MySoft}]),
                            CliL0 = [{RidT, SrvIdT, NameT, LookIdT} || #home_visitor{id = RoleIdT = {RidT, SrvIdT}, name = NameT, time = Time, look_id = LookIdT} <- Visitors, RoleIdT =/= RoleId, Time + ?hour_s(home_data:get_const(visitor_show_time)) > Now],
                            CliL = lists:sublist([{Rid, SrvId, RoleName, LookId} | CliL0], home_data:get_const(visitors_num_limit)),  %% 重复访问则用新的数据
                            Worship = var:get_role_var_cluster(TarRoleId, other, ?var_role_var_worship_home, 0),
                            WorshipStatus = role_misc:worship_status(Role, TarRoleId, ?role_worship_type_home),
                            {WallBid, LandBid, HomeUnit, Soft} = case Floor == 1 of
                                                                     true ->
                                                                         {WallBid0, LandBid0, HomeUnit0, Soft0};
                                                                     _ ->
                                                                         case lists:keyfind(Floor, #home_floor.floor, FloorList) of
                                                                             #home_floor{wall_bid = WallBid2, land_bid = LandBid2, home_unit = HomeUnit2, soft = Soft2} ->
                                                                                 {WallBid2, LandBid2, HomeUnit2, Soft2};
                                                                             _ -> %% 假如没找到，则给他一个初始化吧
                                                                                 ?ERR("别人访问~w的~w层房间，居然找不到", [TarRoleId, Floor]),
                                                                                 DefaultSoft = home:calc_soft([?home_unit_land_all_default, ?home_unit_wall_all_default]),  %% 默认地板和墙壁
                                                                                 {?home_unit_wall_all_default, ?home_unit_land_all_default, [], DefaultSoft}
                                                                         end
                                                                 end,
                            CliData = {?true, <<>>, TarRid, TarSrvId, HomeName, TarLookId, Worship, WorshipStatus, Soft, WallBid, LandBid, HomeUnit, CliL, TarName, Floor},
                            NewLastVisitors = case LastVisitors of
                                                  [_ | _] ->
                                                      case lists:member(TarRoleId, LastVisitors) of
                                                          true -> LastVisitors;
                                                          _ ->
                                                              {NewLV, DelLV} = list_util:split(home_data:get_const(figure_existence_at_once_limit), [TarRoleId | LastVisitors]),
                                                              [cluster_lib:cast(DelSrvId, home_mgr, info, [{del_visit, DelTarId, RoleId}])  || DelTarId = {_, DelSrvId} <- DelLV],
                                                              NewLV
                                                      end;
                                                  _ ->  %% 有部分号初始化的时候，该字段不是一个列表，所以直接转换为列表
                                                      [TarRoleId]
                                              end,
                            NewDayVisitors = case lists:member(TarRoleId, DayVisitors) of
                                                 false ->
                                                     cluster_lib:cast(TarSrvId, home_mgr, info, [{update_rank, TarRoleId, visit}]),
                                                     [TarRoleId | DayVisitors];
                                                 _ ->
                                                     DayVisitors
                                             end,
                            Role1 = Role#role{m_home = MHome#m_home{last_visitors = NewLastVisitors, day_visitors = NewDayVisitors}},
                            NRole = role_trigger:fire(#evt_visit_home{}, Role1),
                            {ok, NRole, CliData};
                        _ ->
                            {false, ?T("第二层暂未开启")}
                    end;
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("未满足开放条件")}
    end.

%% 摆放家具
-spec put_furniture(#role{}, pos_integer(), pos_integer(), list(), pos_integer()) -> {ok, #role{}, pos_integer(), pos_integer(), pos_integer(), list()} | {false, bitstring()}.
put_furniture(Role = #role{id = RoleId, name = RoleName, m_home = MHome = #m_home{list = NowList, max_soft = MaxSoft, max_sum_soft = MaxSumSoft, floor_list = FloorList}}, WallBid, LandBid, List, 1) -> %% 第一层按原本操作
    case check_furniture(WallBid, LandBid, List) of
        {false, Msg} ->
            {false, Msg};
        true ->
            LossItems0 = [{Bid, 1} || {Bid, _, _} <- List],
            LossItems = [{WallBid, 1}, {LandBid, 1} | LossItems0],
            NewGainList0 = NowList -- LossItems,
            NewLossItems0 = LossItems -- NowList,
            NewGainList = item_lib:merge(NewGainList0, []),   %% 为了防止多个相同的值导致客户端数据不一致，所以做合并操作
            NewLossItems = item_lib:merge(NewLossItems0, []),
            Gain = format:val_to_gain(NewGainList, change),
            Loss = format:val_to_loss(NewLossItems, change),
            GL = Gain ++ Loss,
            case role_gain:do(Role, GL) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, Role1} ->
                    AllBidList0 = [Bid || {Bid, _, _} <- List],
                    AllBidList = [WallBid, LandBid | AllBidList0],
                    NewSoft = calc_soft(AllBidList),
                    case home_mgr:check_put_furniture(RoleId, RoleName, WallBid, LandBid, NewSoft, List, 1) of
                        ok ->
                            log:log_gain(GL, Role, Role1, ?LS("家园玩法"), util:fbin("摆放家具~w ~w ~w ~w", [WallBid, LandBid, List, NewSoft])),
                            log:save(soft, {Role, util:fbin("舒适度:~w", [NewSoft])}),
                            NewMaxSoft = util:if_true(NewSoft > MaxSoft, NewSoft, MaxSoft),
                            NewSumSoft = NewSoft + lists:sum([SoftT || {_, SoftT, _} <- FloorList]),
                            NewMaxSumSoft = util:if_true(NewSumSoft > MaxSumSoft, NewSumSoft, MaxSumSoft),
                            Role2 = Role1#role{m_home = MHome#m_home{list = LossItems, soft = NewSoft, max_soft = NewMaxSoft, max_sum_soft = NewMaxSumSoft}},
                            NRole = role_trigger:fire(#evt_home_soft{soft = NewSoft}, Role2),
                            push_change_data(NRole),
                            {MaxSoftFloor, MaxFloorSoft} = calc_max_soft_floor(NRole),
                            OtherBid = calc_other_bid(NRole, 1),
                            {ok, NRole, NewSoft, MaxSoftFloor, NewMaxSumSoft, OtherBid, MaxFloorSoft};
                        {false, Msg} ->
                            {false, Msg};
                        _ERR ->
                            ?ERR("~ts无法保存家园~w", [Role#role.name, _ERR]),
                            {false, ?T("暂时无法保存")}
                    end
            end
    end;
put_furniture(Role = #role{id = RoleId, name = RoleName, m_home = MHome = #m_home{max_soft = MaxSoft, soft = Soft, open_floor = OpenFloor, max_sum_soft = MaxSumSoft, floor_list = FloorList}}, WallBid, LandBid, List, Floor) -> %% 其他层取列表数据
    case lists:member(Floor, OpenFloor) of
        true ->
            case check_furniture(WallBid, LandBid, List) of
                {false, Msg} ->
                    {false, Msg};
                true ->
                    case lists:keyfind(Floor, 1, FloorList) of
                        {_, _, NowList} ->
                            LossItems0 = [{Bid, 1} || {Bid, _, _} <- List],
                            LossItems = [{WallBid, 1}, {LandBid, 1} | LossItems0],
                            NewGainList0 = NowList -- LossItems,
                            NewLossItems0 = LossItems -- NowList,
                            NewGainList = item_lib:merge(NewGainList0, []),   %% 为了防止多个相同的值导致客户端数据不一致，所以做合并操作
                            NewLossItems = item_lib:merge(NewLossItems0, []),
                            Gain = format:val_to_gain(NewGainList, change),
                            Loss = format:val_to_loss(NewLossItems, change),
                            GL = Gain ++ Loss,
                            case role_gain:do(Role, GL) of
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role1} ->
                                    AllBidList0 = [Bid || {Bid, _, _} <- List],
                                    AllBidList = [WallBid, LandBid | AllBidList0],
                                    NewSoft = calc_soft(AllBidList),
                                    case home_mgr:check_put_furniture(RoleId, RoleName, WallBid, LandBid, NewSoft, List, Floor) of
                                        ok ->
                                            log:log_gain(GL, Role, Role1, ?LS("家园玩法"), util:fbin("摆放~w层家具~w ~w ~w ~w", [Floor, WallBid, LandBid, List, NewSoft])),
                                            log:save(soft, {Role, util:fbin("舒适度:~w", [NewSoft])}),
                                            NewMaxSoft = util:if_true(NewSoft > MaxSoft, NewSoft, MaxSoft),
                                            NewFloorList = lists:keystore(Floor, 1, FloorList, {Floor, NewSoft, LossItems}),
                                            NewSumSoft = Soft + lists:sum([SoftT || {_, SoftT, _} <- NewFloorList]),
                                            NewMaxSumSoft = util:if_true(NewSumSoft > MaxSumSoft, NewSumSoft, MaxSumSoft),
                                            Role2 = Role1#role{m_home = MHome#m_home{max_soft = NewMaxSoft, floor_list = NewFloorList, max_sum_soft = NewMaxSumSoft}},
                                            NRole = role_trigger:fire(#evt_home_soft{soft = NewSoft}, Role2),
                                            push_change_data(NRole),
                                            {MaxSoftFloor, MaxFloorSoft} = calc_max_soft_floor(NRole),
                                            OtherBid = calc_other_bid(NRole, Floor),
                                            {ok, NRole, NewSoft, MaxSoftFloor, NewMaxSumSoft, OtherBid, MaxFloorSoft};
                                        {false, Msg} ->
                                            {false, Msg};
                                        _ERR ->
                                            ?ERR("~ts无法保存家园~w", [Role#role.name, _ERR]),
                                            {false, ?T("暂时无法保存")}
                                    end
                            end;
                        _ERR ->
                            ?ERR("~ts居然无法保存~w层家园~w", [Role#role.name, Floor, _ERR]),
                            {false, ?T("暂时无法保存")}
                    end
            end;
        _ ->
            {false, ?T("该层尚未开放")}
    end.

%% 检查是否都是家具
check_furniture(WallBid, LandBid, List) ->
    WallType = home_data:get_type(WallBid),
    LandType = home_data:get_type(LandBid),
    if
        WallType =/= ?home_unit_type_wall_all -> {false, ?T("没有布置墙壁呢")};
        LandType =/= ?home_unit_type_land_all -> {false, ?T("没有布置地板呢")};
        true ->
            case lists:all(fun({Bid, _, _}) -> home_data:get_type(Bid) =/= undefined end, List) of
                true -> true;
                _ -> {false, ?T("存在不是家具的道具")}
            end
    end.

%% 计算舒适度
calc_soft(BidList) ->
    CountBidList = list_util:calc_element_count(BidList),
    Fun = fun({BidT, CountT}, Acc) ->
            MaxCountT = home_data:get_effect_count(BidT),   %% 重复的只有X个有效
            NewCountT = util:if_true(CountT > MaxCountT, MaxCountT, CountT),
            [{BidT, NewCountT} | Acc]
        end,
    EffectBidList = lists:foldl(Fun, [], CountBidList),
    Soft1 = lists:sum([home_data:get_soft(Bid) * CountT || {Bid, CountT} <- EffectBidList]),   %% 所有家具总加成
    FilterBidList = list_util:filter_replicat(BidList),   %% 同一种家具只用一个做套装计算
    SetIdList = [home_data:get_set_id(Bid) || Bid <- FilterBidList],
    SetCountList = list_util:calc_element_count(SetIdList),
    Soft2 = lists:sum([home_data:get_set_soft({SetId, Num}) || {SetId, Num} <- SetCountList]),  %% 套装总加成
    Soft1 + Soft2.

%% @doc 推送外观列表
-spec push_info(#role{}) -> ok.
push_info(#role{m_home = #m_home{look_id = LookId, max_soft = MaxSoft, look_list = LookList}, m_room_feat = #m_room_feat{finish = Finish}}) ->
    IsFinish = util:if_true(lists:keymember(home_data:get_const(open_experience_condition), 1, Finish), ?true, ?false),
    sys_conn:pack_send(26004, {LookId, MaxSoft, LookList, IsFinish}),
    ok.

%% 初始化家园形象
-spec first_choose(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
first_choose(Role = #role{m_home = MHome = #m_home{look_list = []}}, LookId) -> %% 家园形象为空时才可以选择
    Cond = [{lev, home_data:get_const(open_lev)}, {finish_room_feat, home_data:get_const(open_experience_condition)}],
    case role_misc:check_open_cond(Cond, Role) of
        true ->
            case home_data:is_first_choose(LookId) of
                1 ->
                    NRole = Role#role{m_home = MHome#m_home{look_list = [LookId], look_id = LookId}},
                    push_info(NRole),
                    {ok, NRole};
                _ ->
                    {false, ?T("该形象不是初始形象")}
            end;
        {false, Msg} ->
            {false, Msg}
    end;
first_choose(_, _) ->
    {false, ?T("初始形象已选择")}.

%% 激活形象
-spec activate_look(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
activate_look(Role = #role{m_home = MHome = #m_home{max_soft = MaxSoft, look_list = LookList}}, LookId) ->
    case lists:member(LookId, LookList) of
        false ->
            case home_data:get_home_look(LookId) of
                {OpenSoft, LossCfg} ->
                    case MaxSoft >= OpenSoft of
                        true ->
                            Loss = format:val_to_loss(LossCfg, activate_look),
                            case role_gain:do(Role, Loss) of
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role1} ->
                                    log:log_gain(Loss, Role, Role1, ?LS("家园玩法"), util:fbin("解锁形象 ~w", [LookId])),
                                    NRole = Role1#role{m_home = MHome#m_home{look_list = [LookId | LookList]}},
                                    {ok, NRole}
                            end;
                        _ ->
                            {false, util:fbin(?T("达到舒适度~w可购买"), [OpenSoft])}
                    end;
                _ ->
                    {false, ?T("非家园形象")}
            end;
        _ ->
            {false, ?T("该形象已激活")}
    end.

%% 使用物品激活形象
-spec item_activate_look(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
item_activate_look(Role = #role{id = RoleId, m_home = MHome = #m_home{look_list = LookList}}, LookId) ->
    case home_lib:lookup(RoleId) of
        {ok, #home{}} ->
            case lists:member(LookId, LookList) of
                false ->
                    case home_data:get_home_look(LookId) of
                        {_OpenSoft, _LossCfg} ->
                            NRole = Role#role{m_home = MHome#m_home{look_list = [LookId | LookList]}},
                            push_info(NRole),
                            {ok, NRole};
                        _ ->
                            {false, ?T("非家园形象")}
                    end;
                _ ->
                    {false, ?T("该形象已激活")}
            end;
        _ ->
            {false, ?T("家园未解锁")}
    end.


%% 使用形象
-spec use_look(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
use_look(Role = #role{m_home = MHome = #m_home{look_list = LookList}}, LookId) ->
    case lists:member(LookId, LookList) of
        true ->
            NRole = Role#role{m_home = MHome#m_home{look_id = LookId}},
            home_mgr:sync_role(NRole, LookId, look_id),
            push_info(NRole),
            {ok, NRole};
        _ ->
            {false, ?T("该形象尚未激活")}
    end.

%% 随机形象
-spec rand_list(#role{}) -> {false, list()} | {ok, #role{}, list()}.
rand_list(Role = #role{id = RoleId, m_home = MHome = #m_home{last_rand_time = LastRandTime, rand_list = OldRandList}}) ->
    Now = date:unixtime(),
    case LastRandTime + ?minu_s > Now of  %% 每分钟只请求一次
        false ->
            case call_main() of
                {ok, NewRandList0} ->
                    NewRandList = [V || V = #home_rand_visit{id = RoleIdT} <- NewRandList0, RoleIdT =/= RoleId],
                    NRole = Role#role{m_home = MHome#m_home{last_rand_time = Now, rand_list = NewRandList}},
                    {ok, NRole, NewRandList};
                _ ->
                    {false, OldRandList}
            end;
        _ ->
            {false, OldRandList}
    end.

%% 获取日志
-spec get_log(#role{}) -> ok.
get_log(#role{id = RoleId}) ->
    case home_lib:lookup_ext(RoleId) of
        {ok, #home_ext{log = Logs}} ->
            NewLogs = [do_log_ver(Log) || Log <- Logs],
            sys_conn:pack_send(26010, {NewLogs}),
            ok;
        _ ->
            sys_conn:pack_send(26010, {[]}),
            ok
    end.
do_log_ver({home_log, Id, Name, Face, Lev, IsFriend, Type, Time, IntArgs, StrArgs}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_log_ver({home_log, Id, Name, Face, Lev, IsFriend, Type, Time, IntArgs, StrArgs, FaceUpdateTime, FaceFile});
do_log_ver(Data = #home_log{}) ->
    Data;
do_log_ver(Data) ->
    ?ERR("访客记录版本转换失败:~w", [Data]),
    Data.

%% 设置名字
-spec rename(#role{}, bitstring()) -> {ok, #role{}, bitstring()} | {false, bitstring()}.
rename(Role, HomeName0) ->
    HomeName = ?l2b([string_util:trim(?b2l(HomeName0))]),
    NLen = string_util:utf8_len(HomeName),
    case keyword:check(name, HomeName) of
        false ->
            {false, ?T("名字不合法")};
        _ when NLen < 1 orelse NLen > 9 ->
            {false, ?T("名字长度不对")};
        _ ->
            home_mgr:sync_role(Role, HomeName, name),
            NRole = role_trigger:fire(#evt_rename_home{}, Role),
            {ok, NRole, HomeName}
    end.

%% 触发新增套装奖励领取
-spec fire(#role{}, #evt_get_item{}) -> #role{}.
fire(Role = #role{m_home = MHome = #m_home{set_list = SetList}}, #evt_get_item{base_id = BaseId}) ->
    case home_data:get_set_id(BaseId) of
        SetId when SetId =/= 0 ->
            HomeUnitSet = #home_unit_set{collect = Collect} = list_util:keyfind(SetId, #home_unit_set.set_id, SetList, #home_unit_set{set_id = SetId}),
            case lists:member(BaseId, Collect) of
                false ->
                    NewCollect = [BaseId | Collect],
                    NewHomeUnitSet = HomeUnitSet#home_unit_set{collect = NewCollect},
                    NewSetList = lists:keystore(SetId, #home_unit_set.set_id, SetList, NewHomeUnitSet),
                    NRole = Role#role{m_home = MHome#m_home{set_list = NewSetList}},
                    push_set_list(NRole),
                    NRole;
                _ ->
                    Role
            end;
        _ ->
            Role
    end.

%% 推送套装奖励情况
-spec push_set_list(#role{}) -> ok.
push_set_list(#role{m_home = #m_home{set_list = SetList}}) ->
    sys_conn:pack_send(26013, {SetList}),
    ok.

%% 领取套装奖励
-spec take_set_reward(#role{}, pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
take_set_reward(Role = #role{m_home = #m_home{set_list = SetList0}}, RewardId) ->
    case home_data:get_set_reward(RewardId) of
        {SetId, SetNum, Reward} ->
            case lists:keyfind(SetId, #home_unit_set.set_id, SetList0) of
                 #home_unit_set{reward = RewardList0, collect = Collect} ->
                    Len = length(Collect),
                    IsGain = lists:member(RewardId, RewardList0),
                    if
                        IsGain -> {false, ?T("该奖励已领取")};
                        SetNum > Len -> {false, ?T("未达到领取条件")};
                        true ->
                            Gain = format:val_to_gain(Reward, home_set_reward),
                            case role_gain:do_notice(Role, Gain) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, Role1 = #role{m_home = MHome = #m_home{set_list = SetList}}} ->  %% 这里再取一次数据，以免奖励投放了家具，导致损益后触发修改了数据
                                    HomeUnitSet = #home_unit_set{reward = RewardList} = lists:keyfind(SetId, #home_unit_set.set_id, SetList),
                                    NewHomeUnitSet = HomeUnitSet#home_unit_set{reward = [RewardId | RewardList]},
                                    NewSetList = lists:keystore(SetId, #home_unit_set.set_id, SetList, NewHomeUnitSet),
                                    NRole = Role1#role{m_home = MHome#m_home{set_list = NewSetList}},
                                    log:log_gain(Gain, Role, NRole, ?LS("家园玩法"), util:fbin("套装奖励~w", [RewardId])),
                                    push_set_list(NRole),
                                    {ok, NRole}
                            end
                    end;
                _ ->
                    {false, ?T("未达到领取条件")}
            end;
        _ ->
            {false, ?T("奖励不存在")}
    end.

%% @doc 获取排行榜
-spec get_ranks(#role{}) -> {pos_integer(), pos_integer(), list()}.
get_ranks(#role{id = RoleId}) ->
    Max = home_data:get_const(rank_list_limit),
    List = get_rank_list(1, Max, []),
    {MyRank, MyScore} = case lists:keyfind(RoleId, #home_rank_rc.id, List) of
                 #home_rank_rc{rank = Rank, score = Score} when Rank > 0 -> {Rank, Score};
                 _ ->
                     case home_mgr:roleid_rank(RoleId) of
                         #home_rank_rc{rank = RankT, score = ScoreT} ->
                             {RankT, ScoreT};
                         _ ->
                             {0, 0}
                     end
             end,
    {MyRank, MyScore, List}.
get_rank_list(Start, Num, L) when Start > Num -> lists:reverse(L);
get_rank_list(Start, Num, L) ->
    case catch ets:lookup(home_rank, Start) of
        [Info = #home_rank_rc{} | _] -> get_rank_list(Start + 1, Num, [Info | L]);
        _ -> lists:reverse(L)
    end.

%% 设置主居室
-spec set_main_floor(#role{}, pos_integer()) -> {ok, #role{}, pos_integer()} | {false, bitstring()}.
set_main_floor(Role = #role{m_home = MHome = #m_home{open_floor = OpenFloor}}, MainFloor) ->
    case lists:member(MainFloor, OpenFloor) of
        true ->
            home_mgr:sync_role(Role, MainFloor, main_floor),
            NRole = Role#role{m_home = MHome#m_home{main_floor = MainFloor}},
            {NewMaxFloor, _} = calc_max_soft_floor(NRole),
            {ok, NRole, NewMaxFloor};
        _ ->
            {false, ?T("该层尚未开通")}
    end.

%% 计算最大舒适度楼层
calc_max_soft_floor(#role{m_home = #m_home{soft = Soft1, floor_list = FloorList, main_floor = MainFloor}}) ->
    Fun = fun({FloorT, SoftT, _}, {MaxFloorT, MaxSoftT}) ->
            case SoftT > MaxSoftT orelse (SoftT >= MaxSoftT andalso MainFloor == FloorT) of  %% 若是主居室为最大，则优先主居室
                true -> {FloorT, SoftT};
                _ -> {MaxFloorT, MaxSoftT}
            end
        end,
    {MaxFloor, MaxSoft} = lists:foldl(Fun, {0, 0}, [{1, Soft1, []} | FloorList]),
    {MaxFloor, MaxSoft}.

%% 计算其他层的道具
calc_other_bid(#role{m_home = #m_home{floor_list = FloorList, list = List}}, Floor) ->
    ItemList = [{1, List} | [{FloorT, BidL}  || {FloorT, _, BidL} <- FloorList]],  %% 把第一层的也并进来
    OtherFloorItems = lists:flatten([BidL || {FloorT, BidL} <- ItemList, FloorT =/= Floor]),
    item_lib:merge(OtherFloorItems, []).

call_main() ->
    case sys_env:get(home_merge_status, false) of
        true ->
            home_mgr:call(get_rand_visit);  %% 合服时直接从本服取数据
        _ ->
            cluster_dynamic_group:call_main(?cluster_group_type_normal, home_mgr, call, [get_rand_visit])
    end.