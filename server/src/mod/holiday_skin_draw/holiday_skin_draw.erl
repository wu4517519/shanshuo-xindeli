%%----------------------------------------------------
%% 不放回皮肤抽奖
%%
%% @author xxxx@xxx.xxx
%%----------------------------------------------------
-module(holiday_skin_draw).
-export([
    lottery/1
    ,get_information/1
    ,zero_flush/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday.hrl").
-include("gain.hrl").
-include("package.hrl").
-include("item.hrl").
-include("log.hrl").

%%1星等额钻石
-define(change_diamo, holiday_skin_draw_data:get_const(change_diamo)).
%%1星转换金币
-define(change_gold, holiday_skin_draw_data:get_const(change_gold)).
%%祈愿星石
-define(item, holiday_skin_draw_data:get_const(item)).

%% @doc 0点判断活动结束了没有
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{p_bag = PBag}) ->
    NewRole =
    case holiday_lib:get_open_holiday(Role, [?hd_993036_func_skin_draw]) of
        #holiday{} ->
            Role;
        _ ->
            Id = ?item,
            {_, HasNum} = package:count(by_base_id, Id, PBag),
            case HasNum > 0 of
                true ->
                    Loss = format:val_to_loss([{Id, HasNum}], holiday_skin_draw),
                    case role_gain:do(Role, Loss) of
                        {ok, LossRole} ->
                            log:log_gain(Loss, Role, LossRole, ?LS("不放回皮肤抽奖"), ?LS("活动结束回收消耗")),
                            {ChangeId, Num} = ?change_gold,
                            Items = [{ChangeId, Num * HasNum}],
                            {ok, MailRole} = mail:add(LossRole, {?T("皮肤活动道具返还"), ?T("亲爱的冒险者大人：\n这是您在暗影暴君皮肤抽奖活动中尚未使用的道具，现活动已结束，道具1：1返还10万金币，请查收。"), Items, [], ?mail_skin_draw}),
                            MailRole;
                        _ ->
                            Role
                    end;
                _ ->
                    Role
            end
   end,
    {ok, NewRole}.


%% @doc 不放回皮肤抽奖
-spec lottery(#role{}) -> {ok, #role{}} | {false, string()}.
lottery(Role) ->
    %%检查条件，扣除资产，抽奖
    do_lottery([check_cond, loss, get_lottery], Role, #{}).

%% @doc 获得活动信息
-spec get_information(#role{}) -> {pos_integer(), pos_integer(), pos_integer()}.
get_information(Role) ->
    Data =
        case holiday_lib:get_holiday_value(Role, ?hd_993036_func_skin_draw) of
            {Time, ItemList} ->
                case holiday_lib:get_open_holiday(Role, [?hd_993036_func_skin_draw]) of
                    #holiday{end_time = EndTime} ->
                        Now = date:unixtime(),
                        LastTime = max(0, EndTime - Now),
                        case holiday_skin_draw_data:get_loss(Time) of
                            {Lottery, _, _} ->
                                NewItemList =
                                case ItemList of
                                    [] when Time < 2 ->
                                        holiday_skin_draw_data:get_all();
                                    _ ->
                                        ItemList
                                end,
                                SortList = [Sort || {_, _, _, _, _, _, Sort} <- NewItemList],
                                {Time, LastTime, Lottery, SortList};
                            _ ->
                                case holiday_skin_draw_data:get_loss(max(1, Time - 1)) of
                                    {Lottery, _, _} ->
                                        {Time, LastTime, Lottery, []};
                                    _ ->
                                        {Time, LastTime, 1001, []}
                                end
                        end;
                    _ ->
                        {0, 0, 0, []}
                end;
            _ ->
                {0, 0, 0, []}
        end,
    Data.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%处理抽奖
do_lottery([], Role, #{sort := Sort, time := Time}) ->
    {ok, Role, Sort, Time};
do_lottery([One | Rest], Role, Args) ->
    case do_lottery(One, Role, Args) of
        ok ->
            do_lottery(Rest, Role, Args);
        {ok, NewRole} ->
            do_lottery(Rest, NewRole, Args);
        {ok, NewRole, NewArgs} ->
            do_lottery(Rest, NewRole, NewArgs);
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("抽奖失败")}
    end;
do_lottery(check_cond, Role, Args) ->
%%    case holiday_lib:get_open_holiday(Role, [?hd_3036_func_skin_draw, ?hd_93036_func_skin_draw, ?hd_993036_func_skin_draw]) of
    case holiday_lib:get_open_holiday(Role, [?hd_993036_func_skin_draw]) of
        Holiday = #holiday{} ->
            {ok, Role, Args#{holiday => Holiday}};
        _ ->
            {false, ?T("活动未开启")}
    end;
do_lottery(loss, Role = #role{p_bag = PBag}, Args) ->
    case holiday_lib:get_holiday_value(Role, ?hd_993036_func_skin_draw) of
        {Time, ItemList} ->
            case holiday_skin_draw_data:get_loss(Time) of
                {Lottery, Id, Num} ->
                    {_, HasNum} = package:count(by_base_id, Id, PBag),
                    Loss =
                        case HasNum >= Num of
                            true ->
                                format:val_to_loss([{Id, Num}], holiday_skin_draw);
                            _ ->
                                DiffCount = max(0, Num - HasNum),
                                {ReplaceId, ReplaceNum} = ?change_diamo,
                                format:val_to_loss([{Id, HasNum}, {ReplaceId, ReplaceNum * DiffCount}], holiday_skin_draw)
                        end,
                    case role_gain:do(Role, Loss) of
                        {ok, NewRole} ->
                            log:log_gain(Loss, Role, NewRole, ?LS("不放回皮肤抽奖"), ?LS("抽奖消耗")),
                            {ok, NewRole, Args#{item_list => ItemList, lottery => Lottery, time => Time}};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg} ;
                        _ ->
                            {false, ?T("资产扣除失败")}
                    end;
                _ ->
                    {false, ?T("抽奖次数已满")}
            end;
        _ ->
            {false, ?T("参数错误")}
    end;
do_lottery(get_lottery, Role, Args = #{item_list := ItemList, lottery := Lottery, time := Time, holiday := Holiday}) ->
    case ItemList of
        [] when Time < 2 ->
            AllItemList = holiday_skin_draw_data:get_all(),
            do_get_lottery(AllItemList, Lottery, Time, Holiday, Role, Args);
        [] ->
            {false, ?T("奖品已抽完")};
        _ ->
            do_get_lottery(ItemList, Lottery, Time, Holiday, Role, Args)
    end;
do_lottery(_, _, _) ->
    {false, ?T("参数错误")}.

do_get_lottery(ItemList, Lottery, Time, Holiday = #holiday{camp_id = CampId}, Role, Args) ->
    ItemList1 = [Item || Item = {ILottery, _, _, _, _, MustTime, _} <- ItemList, ILottery =:= Lottery, Time =:= MustTime],
    case ItemList1 of
        [] ->
            ItemList2 = [Item || Item = {ILottery1, _, _, _, NeverTime, _, _} <- ItemList, ILottery1 =:= Lottery, Time > NeverTime],
            case util:rand_list(ItemList2, 4) of
                Reward = {_, ItemId, Num, _, _, _, Sort} ->
                    Gain = format:val_to_gain([{ItemId, Num}], holiday_skin_draw),
                    case role_gain:do(Role, Gain) of
                        {ok, NewRole} ->
                            put(skin_draw, [{ItemId, Num}]),
                            log:log_gain(Gain, Role, NewRole, ?LS("不放回皮肤抽奖"), ?LS("获得奖品")),
                            NewItemList = ItemList -- [Reward],
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewTime = Time + 1,
                            NewRole1 = holiday_lib:set_tv_val(CampId, NewRole, {NewTime, NewItemList}, ExpireSec),
                            {ok, NewRole1, Args#{sort => Sort, time => NewTime}};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg} ;
                        _ ->
                            {false, ?T("奖品无法获得")}
                    end;
                _ ->
                    {false, ?T("奖品已经抽完拉")}
            end;
        _ ->
            case util:rand_list(ItemList1, 4) of
                Reward = {_, ItemId, Num, _, _, _, Sort} ->
                    Gain = format:val_to_gain([{ItemId, Num}], holiday_skin_draw),
                    case role_gain:do(Role, Gain) of
                        {ok, NewRole} ->
                            put(skin_draw, [{ItemId, Num}]),
                            log:log_gain(Gain, Role, NewRole, ?LS("不放回皮肤抽奖"), ?LS("获得奖品")),
                            NewItemList = ItemList -- [Reward],
                            ExpireSec = holiday_lib:get_tv_timeout(Holiday),
                            NewTime = Time + 1,
                            NewRole1 = holiday_lib:set_tv_val(CampId, NewRole, {NewTime, NewItemList}, ExpireSec),
                            {ok, NewRole1, Args#{sort => Sort, time => NewTime}};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg} ;
                        _ ->
                            {false, ?T("奖品无法获得")}
                    end;
                _ ->
                    {false, ?T("奖品已经抽完拉")}
            end
    end.
