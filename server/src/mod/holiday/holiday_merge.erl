%%----------------------------------------------------
%% 合服时处理活动数据
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_merge).
-export([
    merge_data/1
]).
-include("common.hrl").
-include("role.hrl").
-include("var.hrl").
-include("holiday.hrl").

%% @doc 合服清除活动数据
-spec merge_data(#role{}) -> {ok, #role{}}.
merge_data(Role) ->
    case sys_env:get(merge_index, 0) of
        0 ->
            {ok, Role};
        MergeIdx ->
            case MergeIdx > var:get_var(Role, other, ?var_other_holiday_merge_ver, 0) of
                true ->
                    {ok, NRole} = del_timeout_data(Role),
                    {ok, var:set_var(NRole, other, ?var_other_holiday_merge_ver, MergeIdx)};
                _ ->
                    {ok, Role}
            end
    end.

%% 合服清除timeoutvar
del_timeout_data(Role = #role{id = {_, Sid}, m_var = #m_var{timeout_vars = TimeOutVars}}) ->
    CampIds = lookup(Sid),
    {Role1 = #role{m_var = MVar = #m_var{other_vars = OtherVars}}, NewTimeOutVars, DelVals} = merge_do_holiday_val(Role, CampIds, TimeOutVars, [], []),
    {ok, Role1#role{m_var = MVar#m_var{timeout_vars = NewTimeOutVars, other_vars = [{999999, DelVals} | OtherVars]}}}.
merge_do_holiday_val(Role, _CampIds, [], L, DelList) ->
    {Role, lists:reverse(L), DelList};
merge_do_holiday_val(Role, CampIds, [{{holiday, Id}, {T, Val}} | Others], L, DelList) ->
    case holiday_lib:get_holiday_data(Id) of
        Holiday = #holiday{start_time = {open_day, _}} ->
            case lists:member(Id, CampIds) of
                true ->
                    NRole = do_merge_del_val(Role, Holiday, Val),
                    merge_do_holiday_val(NRole, CampIds, Others, L, [{{holiday, Id}, {T, Val}} | DelList]);
                _ ->
                    merge_do_holiday_val(Role, CampIds, Others, [{{holiday, Id}, {T, Val}} | L], DelList)
            end;
        _ ->
            merge_do_holiday_val(Role, CampIds, Others, [{{holiday, Id}, {T, Val}} | L], DelList)
    end;
merge_do_holiday_val(Role, CampIds, [Val | Others], L, DelList) ->
    merge_do_holiday_val(Role, CampIds, Others, [Val | L], DelList).

%% 对应活动补偿处理(由于从表里读的数据，所以tbid还没初始化)
do_merge_del_val(Role, #holiday{bid = Bid, reward = [Reward, _], title = Title1}, {_Count, Lists})
    when Bid =:= ?hd_97001_func_coin orelse Bid =:= ?hd_97002_rank_fast_combat orelse Bid =:= ?hd_97003_rank_shipping ->
    Fun = fun({Aim, _NeedCount, Award, _BStr}, Acc) ->
        case list_util:keyfind(Aim, Lists, ?holiday_status_not) of
            ?holiday_status_after ->
                Acc;
            _ ->
                item_lib:merge(Award, Acc)
        end
    end,
    Award = lists:foldl(Fun, [], Reward),
    Title = util:fbin(?T("合服~ts奖励补发"), [Title1]),
    Content = ?T("亲爱的冒险者大人，附件是您排行活动任务目标的合服补偿，请注意查收"),
    send_mail(Role, Award, Title, Content);
do_merge_del_val(Role, #holiday{bid = Bid, reward = [Reward, _], title = Title1}, {_Count, _RankCount, Lists}) when Bid =:= ?hd_97004_rank_expedition ->
    Fun = fun({Aim, _NeedCount, Award, _BStr}, Acc) ->
        case list_util:keyfind(Aim, Lists, ?holiday_status_not) of
            ?holiday_status_after -> Acc;
            _ ->
                item_lib:merge(Award, Acc)
        end
    end,
    Award = lists:foldl(Fun, [], Reward),
    Title = util:fbin(?T("合服~ts奖励补发"), [Title1]),
    Content = ?T("亲爱的冒险者大人，附件是您排行活动任务目标的合服补偿，请注意查收"),
    send_mail(Role, Award, Title, Content);
do_merge_del_val(Role, #holiday{bid = Bid, reward = [Reward, _], title = Title1}, {_Count, _MaxId, _MaxNum, Lists}) when Bid =:= ?hd_97005_rank_adventure ->
    Fun = fun({Aim, _NeedCount, Award, _BStr}, Acc) ->
        case list_util:keyfind(Aim, Lists, ?holiday_status_not) of
            ?holiday_status_after -> Acc;
            _ ->
                item_lib:merge(Award, Acc)
        end
    end,
    Award = lists:foldl(Fun, [], Reward),
    Title = util:fbin(?T("合服~ts奖励补发"), [Title1]),
    Content = ?T("亲爱的冒险者大人，附件是您排行活动任务目标的合服补偿，请注意查收"),
    send_mail(Role, Award, Title, Content);
do_merge_del_val(Role, #holiday{bid = Bid, reward = [Reward, _], title = Title1}, {_Count, Lists}) when Bid =:= ?hd_97009_rank_secret_dun ->
    Time = date:parse_time({2019,12,19,23,59,59}),
    Now = date:unixtime(),
    case Now < Time of
        true ->  %% 2019.12.19第一次开活动时，合服不处理
            Role;
        _ ->
            Fun = fun({Aim, _NeedCount, Award, _BStr}, Acc) ->
                case list_util:keyfind(Aim, Lists, ?holiday_status_not) of
                    ?holiday_status_after -> Acc;
                    _ ->
                        item_lib:merge(Award, Acc)
                end
                  end,
            Award = lists:foldl(Fun, [], Reward),
            Title = util:fbin(?T("合服~ts奖励补发"), [Title1]),
            Content = ?T("亲爱的冒险者大人，附件是您排行活动任务目标的合服补偿，请注意查收"),
            send_mail(Role, Award, Title, Content)
    end;
do_merge_del_val(Role, #holiday{title = Title1, bid = Bid, reward = Reward}, {_AccVal, GetAimList})
    when Bid =:= ?hd_91022_rmb_charge_acc orelse Bid =:= ?hd_91028_rmb_charge_acc orelse Bid =:= ?hd_91052_rmb_charge_acc orelse Bid =:= ?hd_91054_rmb_charge_acc ->
    Fun = fun({Aim, Award, _}, Acc) ->
        case lists:keyfind(Aim, 1, GetAimList) of
            {Aim, ?holiday_status_act} ->
                item_lib:merge(Award, Acc);
            _ ->
                Acc
        end
    end,
    Award = lists:foldl(Fun, [], Reward),
    Title = util:fbin(?T("合服~ts奖励补发"), [Title1]),
    Content = color:msg(?T("冒险者大人：\n这是您在~ts活动中未领取的奖励。请注意查收"), [{green, Title1}]),
    send_mail(Role, Award, Title, Content);
do_merge_del_val(Role, _Holiday, _Val) ->
    Role.

%% 获取合服前服务器正在开启中的活动
lookup(Sid) ->
    case ets:lookup(holiday_merge_holiday, Sid) of
        [{Sid, CampIds, _}|_] ->
            CampIds;
        _ ->
            []
    end.

%% 发送邮件
send_mail(Role, [], _Title, _Content) -> Role;
send_mail(Role, Award, Title, Content) ->
    {MailAssets, MailItems} = format:split_assets_items(Award),
    Mail = {Title, Content, MailAssets, MailItems,  Title},
    {ok, NRole} = mail:add(Role, Mail),
    NRole.