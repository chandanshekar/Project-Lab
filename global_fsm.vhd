----------------------------------------------------------------------------------
-- Module Name:    global_fsm - rtl
-- Description:    Global FSM for clock module - controls which page/mode is displayed
--                 
--                 States (Mode key navigation):
--                 TIME -> DATE -> ALARM -> SW_ON -> SW_OFF -> COUNTDOWN -> TIME
--                 
--                 From TIME: +/- keys -> STOPWATCH
--                 DATE: auto-returns to TIME after 3s
--                 Alarm ring interrupts any state
----------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity global_fsm is
  port(
    clk   : in  std_logic;
    reset : in  std_logic;

    en_1  : in  std_logic;
    en_10 : in  std_logic;

    key_mode_imp    : in std_logic;
    key_plus_minus  : in std_logic;
    key_action_imp  : in std_logic;
    key_action_long : in std_logic;
    key_plus_imp    : in std_logic;
    key_minus_imp   : in std_logic;
    key_enable      : in std_logic;

    date_timeout : in std_logic;

    alarm_set    : in std_logic;
    alarm_ring   : in std_logic;

    -- outputs - expanded to 3 bits for more pages
    page_id               : out std_logic_vector(2 downto 0);
    gate_alarm_inputs     : out std_logic;
    gate_stopwatch_inputs : out std_logic;
    gate_sw_on_inputs     : out std_logic;
    gate_sw_off_inputs    : out std_logic;
    gate_countdown_inputs : out std_logic;
    frame_tick            : out std_logic
  );
end global_fsm;

architecture Behavioral of global_fsm is
  type t_state is (ST_RESET, ST_TIME, ST_DATE, ST_ALARM, ST_SW_ON, ST_SW_OFF, ST_COUNTDOWN, ST_STOPWATCH);

  -- Page IDs (3 bits now)
  constant PAGE_TIME_C      : std_logic_vector(2 downto 0) := "000";
  constant PAGE_DATE_C      : std_logic_vector(2 downto 0) := "001";
  constant PAGE_ALARM_C     : std_logic_vector(2 downto 0) := "010";
  constant PAGE_SW_ON_C     : std_logic_vector(2 downto 0) := "011";
  constant PAGE_SW_OFF_C    : std_logic_vector(2 downto 0) := "100";
  constant PAGE_COUNTDOWN_C : std_logic_vector(2 downto 0) := "101";
  constant PAGE_STOPWATCH_C : std_logic_vector(2 downto 0) := "110";

  signal state_reg, state_next : t_state;
  signal state_prev_reg, state_prev_next : t_state;
  signal alarm_int_reg, alarm_int_next : std_logic;
  signal frame_tick_reg, frame_tick_next : std_logic;
  signal date_cnt_reg, date_cnt_next : unsigned(1 downto 0);

begin
  frame_tick <= frame_tick_reg;

  ---------------------------------------------------------------------------
  -- P1: state registers
  ---------------------------------------------------------------------------
  p_state: process(clk)
  begin
    if rising_edge(clk) then
      if reset = '1' then
        state_reg      <= ST_TIME;
        state_prev_reg <= ST_TIME;
        alarm_int_reg  <= '0';
        frame_tick_reg <= '0';
        date_cnt_reg   <= (others => '0');
      else
        state_reg      <= state_next;
        state_prev_reg <= state_prev_next;
        alarm_int_reg  <= alarm_int_next;
        frame_tick_reg <= frame_tick_next;
        date_cnt_reg   <= date_cnt_next;
      end if;
    end if;
  end process;

  ---------------------------------------------------------------------------
  -- P2: next-state logic
  ---------------------------------------------------------------------------
  p_next: process(state_reg, state_prev_reg, alarm_int_reg, date_cnt_reg,
                  key_mode_imp, key_plus_imp, key_minus_imp, key_action_imp,
                  alarm_ring, en_1)
  begin
    state_next      <= state_reg;
    state_prev_next <= state_prev_reg;
    alarm_int_next  <= alarm_int_reg;
    date_cnt_next   <= date_cnt_reg;

    if alarm_int_reg = '0' then
      case state_reg is
        when ST_RESET =>
          state_next <= ST_TIME;

        when ST_TIME =>
          date_cnt_next <= (others => '0');
          
          if alarm_ring = '1' then
            state_prev_next <= ST_TIME;
            state_next      <= ST_ALARM;
            alarm_int_next  <= '1';
          elsif key_mode_imp = '1' then
            state_next <= ST_DATE;
          elsif key_plus_imp = '1' or key_minus_imp = '1' then
            state_next <= ST_STOPWATCH;
          end if;

        when ST_DATE =>
          if alarm_ring = '1' then
            state_prev_next <= ST_DATE;
            state_next      <= ST_ALARM;
            alarm_int_next  <= '1';
          elsif key_mode_imp = '1' then
            state_next     <= ST_ALARM;
            alarm_int_next <= '0';
          else
            -- 3-second auto return
            if en_1 = '1' then
              if date_cnt_reg = "10" then
                state_next    <= ST_TIME;
                date_cnt_next <= (others => '0');
              else
                date_cnt_next <= date_cnt_reg + 1;
              end if;
            end if;
          end if;

        when ST_ALARM =>
          if alarm_ring = '1' then
            alarm_int_next <= '1';
          end if;
          
          if key_mode_imp = '1' then
            state_next <= ST_SW_ON;
          end if;

        when ST_SW_ON =>
          if alarm_ring = '1' then
            state_prev_next <= ST_SW_ON;
            state_next      <= ST_ALARM;
            alarm_int_next  <= '1';
          elsif key_mode_imp = '1' then
            state_next <= ST_SW_OFF;
          end if;

        when ST_SW_OFF =>
          if alarm_ring = '1' then
            state_prev_next <= ST_SW_OFF;
            state_next      <= ST_ALARM;
            alarm_int_next  <= '1';
          elsif key_mode_imp = '1' then
            state_next <= ST_COUNTDOWN;
          end if;

        when ST_COUNTDOWN =>
          if alarm_ring = '1' then
            state_prev_next <= ST_COUNTDOWN;
            state_next      <= ST_ALARM;
            alarm_int_next  <= '1';
          elsif key_mode_imp = '1' then
            state_next <= ST_TIME;
          end if;

        when ST_STOPWATCH =>
          if alarm_ring = '1' then
            state_prev_next <= ST_STOPWATCH;
            state_next      <= ST_ALARM;
            alarm_int_next  <= '1';
          elsif key_mode_imp = '1' then
            state_next <= ST_TIME;
          end if;

        when others =>
          state_next <= ST_TIME;
      end case;

    else
      -- Alarm interrupt active
      if alarm_ring = '0' then
        state_next     <= ST_TIME;
        alarm_int_next <= '0';
      end if;
    end if;
  end process;

  ---------------------------------------------------------------------------
  -- P3: output decode
  ---------------------------------------------------------------------------
  p_out: process(state_reg, en_1, en_10,
                 key_action_imp, key_action_long, key_plus_imp, key_minus_imp, key_enable)
  begin
    page_id               <= PAGE_TIME_C;
    gate_alarm_inputs     <= '0';
    gate_stopwatch_inputs <= '0';
    gate_sw_on_inputs     <= '0';
    gate_sw_off_inputs    <= '0';
    gate_countdown_inputs <= '0';
    frame_tick_next       <= '0';

    case state_reg is
      when ST_TIME =>
        page_id <= PAGE_TIME_C;
        if en_1 = '1' then
          frame_tick_next <= '1';
        end if;

      when ST_DATE =>
        page_id <= PAGE_DATE_C;
        if en_1 = '1' then
          frame_tick_next <= '1';
        end if;

      when ST_ALARM =>
        page_id           <= PAGE_ALARM_C;
        gate_alarm_inputs <= '1';
        if en_1 = '1' or key_action_imp = '1' or key_plus_imp = '1' or key_minus_imp = '1' then
          frame_tick_next <= '1';
        end if;

      when ST_SW_ON =>
        page_id           <= PAGE_SW_ON_C;
        gate_sw_on_inputs <= '1';
        if en_1 = '1' or key_action_imp = '1' or key_plus_imp = '1' or key_minus_imp = '1' then
          frame_tick_next <= '1';
        end if;

      when ST_SW_OFF =>
        page_id            <= PAGE_SW_OFF_C;
        gate_sw_off_inputs <= '1';
        if en_1 = '1' or key_action_imp = '1' or key_plus_imp = '1' or key_minus_imp = '1' then
          frame_tick_next <= '1';
        end if;

      when ST_COUNTDOWN =>
        page_id               <= PAGE_COUNTDOWN_C;
        gate_countdown_inputs <= '1';
        if en_1 = '1' or key_action_imp = '1' or key_plus_imp = '1' or key_minus_imp = '1' then
          frame_tick_next <= '1';
        end if;

      when ST_STOPWATCH =>
        page_id               <= PAGE_STOPWATCH_C;
        gate_stopwatch_inputs <= '1';
        if en_10 = '1' or key_action_imp = '1' or key_plus_imp = '1' or key_minus_imp = '1' then
          frame_tick_next <= '1';
        end if;

      when others =>
        page_id <= PAGE_TIME_C;
    end case;
  end process;

end Behavioral;
